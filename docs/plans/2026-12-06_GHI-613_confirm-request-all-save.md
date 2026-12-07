> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: confirm before a new event requests responses (#613)

## Approach

The new event form and the copy form, both `app/views/events/_form.html.erb` for an unsaved event (N1), wrap the form and a sheet in `shared/confirm_scope`, the way `app/views/events/edit.html.erb` wraps the same form for its delete. The form's own submit is the dialog controller's trigger, and the sheet's primary submits the event form by its id, so `EventsController#create`, its redirect and its notice stay unchanged and AC3 holds by construction. The scope, the trigger attribute and the sheet are drawn under exactly the condition that draws the Fill the list radios, a member the registering row admits on an unsaved event, so the edit screen and a member who may not fill get none of them. Every id the sheet adds carries the form's `namespace`, since the styleguide draws this form once per theme.

`shared/confirm_trigger` and `shared/confirm_sheet` (N2) are not reused: both are delete-shaped, a detached delete form and a `btn-error` primary. The sheet is drawn inline as `app/views/events/_list_filling.html.erb` and `app/views/events/_request_again.html.erb` draw theirs, so no new partial joins the styleguide's coverage list.

What the trigger alone cannot know is whether the request option is picked. `app/javascript/controllers/dialog_controller.js` gains an optional `condition` target, the request radio: `open` reads it at submit time and lets the submit through unless it is checked, so Not now and Reserve save at once (AC5), as does a request picked and then taken back. The `aria-haspopup` and `aria-controls` that `connect()` sets follow the same radio, synced on its group's change and on connect, so Create never promises a dialog it will not open, including on a form drawn again after a refused save with request still picked. With JavaScript off Create saves on the first press, as #612's sheet does.

The count is one public `Event` reader beside `anyone_left_to_reserve?`, counting `unregistered_active_members`: on an unsaved event that is every active member, the set `fill_list` reserves and then asks. It is read at render time, so it cannot follow the status picked on the form: a new event saved as concluded or canceled with request picked asks nobody after the sheet named a number. That edge stays outside this issue, which opens the sheet whenever the request option is picked. The copy keeps #612's title and Close, "Ask 12 members for a response?" over "Creating the event emails every active member, asking for their response.", with the primary "Create and send 12 requests", each count pluralized. The primary names the save as well as the send because nothing is saved until it is pressed, as Clubhouse's "create and share" does, where the send-only sheets on Mobbin (HoneyBook, Amie, Pipedrive) each sit after the record already saves or offer a way to save without notifying. A save the server refuses still draws the form with its errors and the sheet closed (N3), since the primary closes the open sheet as it submits.

## Steps

- ::S1:: Add the public count reader to `app/models/event.rb` with its examples in `spec/models/event_spec.rb`, on an unsaved event built as `new` and `duplicate` build theirs, in a group with two active members, a paused member and an inactive one, so the reader answers 2; one `feat:` commit
- ::S2:: Teach `app/javascript/controllers/dialog_controller.js` the optional `condition` target and the synced popup attributes, and draw the scope, the trigger, the radio's target and the sheet in `app/views/events/_form.html.erb`, giving the form an explicit id carrying `namespace` if `form_with` renders none; update the sentences the change makes false, the controller's comments on `connect()` and `open` and the scope's description in `app/views/shared/_confirm_scope.html.erb`; add to `spec/requests/events_spec.rb` the AC2 examples, the new and copy screens each drawing the sheet with the S1 count, and the guard examples, the edit screen and a member who may not fill drawing no sheet; one `feat:` commit
- ::S3:: In `spec/system/event_form_spec.rb`, turn "takes one way of filling the list, and saves with it picked" into the copy screen's AC3 example, confirming in the sheet; add AC1 for Create event and for Create copy (the press opens the sheet, `be_accessible` with it open, and no Turbo submission recorded), AC3 for Create event, AC4 (Close, Escape and the backdrop each close it, the typed name and the request pick still in the form, nothing submitted), AC5 for Not now and for request picked then taken back to Not now, the popup attributes following the pick, and N3 (confirming with a blank name draws the errors with the sheet closed); one `feat:` commit

Every example that proves a criterion carries a `GHI-613 AC{n}` comment on one line, one per criterion it proves.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-06_GHI-613_confirm-request-all-save.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-06_GHI-613_confirm-request-all-save.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/models/event_spec.rb` passes, the count examples watched failing on the mutation counting `group.members` whatever their status (the paused and the inactive member)
- ::V4:: `mise exec -- bin/rspec spec/requests/events_spec.rb` passes, the AC2 examples watched failing against the pre-fix form, which draws no sheet, and the guard examples watched failing on the mutation drawing the sheet outside the radios' condition
- ::V5:: `mise exec -- bin/rspec spec/system/event_form_spec.rb` passes after `bin/rails tailwindcss:build`, the AC1, AC3, AC4 and N3 examples watched failing against the pre-fix form, whose Create saves at once and opens no sheet, the AC5 examples watched failing on the mutation opening the sheet whatever is picked, and the popup example watched failing on the mutation setting the attributes once on connect, as today
- ::V6:: `mise exec -- bin/rspec spec/styleguide` passes, since `bin/ci` never runs it and the styleguide draws the new event form
- ::V7:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether the sheet's wording reads right to a member about to email the whole group, nor how it sits on a phone and a desktop: those are the owner's look, on the screenshots.

## Open questions

None.

## Settled

None yet.
