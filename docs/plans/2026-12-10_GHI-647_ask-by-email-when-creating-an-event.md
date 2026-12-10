> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: ask by email when creating an event (#647)

## Approach

The roster's request sheet and the new event form's sheet become one dialog, so the switch, its `autocomplete="off"`, the `data-email` flag and the one-grid-cell sentences and labels cannot drift apart. A behaviour-preserving `refactor:` commit lifts the whole `<dialog>` out of `app/views/events/_request_sheet.html.erb` into `app/views/events/_request_dialog.html.erb` (new), taking the id, the count, both sentences and both button labels; both sheets already post through a form whose id is `"#{id}_form"`, so the switch's `form` attribute carries over unchanged (N2).

The new event form then renders that dialog in place of its own, with its own copy: on, "Creating the event emails every active member, asking for their response." and "Create and send N requests"; off, "Creating the event asks every active member for their response, and the event shows on their To do. Nobody gets an email." and "Create and request without email". The switch posts `email=1` with the event form on every save while it is on, "Not now" and "reserve" included, which nothing reads there.

`EventsController#create` includes `ResponseRequestNotice` and passes `email: email_requested?` to `fill_list` (N1). Only a request with the switch off that asked anybody redirects with `requested_flash(count, email: false)`, the info alert with the To do link (N3); every other save keeps "Event was successfully created.", since `fill_list` returns `nil` for "Not now" and a count of zero on a new event is a group with nobody to ask. A refused save redraws the form with the switch back on, and the sheet opens again before the next save, so the manager sees it before anything is sent.

## Steps

- ::S1:: Lift the `<dialog>` from `app/views/events/_request_sheet.html.erb` into `app/views/events/_request_dialog.html.erb` (new), its WHY comments moving with the markup, and map the new partial in `spec/requests/styleguides_spec.rb`'s `rendered_by` and the comment above it; no other spec changes and the roster's examples stay green; one `refactor:` commit
- ::S2:: Render `events/request_dialog` from `app/views/events/_form.html.erb` with the create copy, rewriting that file's WHY that says the request option makes the save email every active member; include `ResponseRequestNotice` in `EventsController`, pass `email:` to `fill_list` and redirect with the info alert on a request without email that asked anybody; rewrite `app/controllers/concerns/response_request_notice.rb`'s header, which names only the roster's sheets; post `email: "1"` in the GHI-602 AC1 example of `spec/requests/events_spec.rb`, which expects the mail; request examples there for AC1 (the new event screen's sheet carries the checked `toggle-success` switch labelled "Ask them by email", posting with the form), AC2 (both sentences and both labels, the sheet starting on email), AC3 (a create with `list_filling: "request"` and no `email` requests every active member and enqueues no mail), AC4 (followed, the event page shows the alert's count, "Nobody was emailed" and the Copy the To do link button) and AC5 (the duplicate screen's sheet carries the switch, and a create from it with `original_id` and no `email` requests without mail); one `feat:` commit
- ::S3:: System examples in `spec/system/event_form_spec.rb`: AC2 (on the new event screen, unchecking the switch shows "Nobody gets an email." and "Create and request without email", checking it again brings back the email sentence and "Create and send 1 request"), AC3 and AC4 (switch off, "Create and request without email", the info alert on the event page, the registrations requested), and AC5 (the same from the copy screen); one `test:` commit

Every example that proves a criterion carries a `GHI-647 AC{n}` comment on one line, one per criterion it proves.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-10_GHI-647_ask-by-email-when-creating-an-event.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-10_GHI-647_ask-by-email-when-creating-an-event.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/requests/events_spec.rb spec/requests/styleguides_spec.rb` passes, the AC1, AC2 and AC5 markup examples watched failing against the pre-fix form, whose sheet has no switch, the AC3 and AC5 create examples against the pre-fix `EventsController#create`, which emails every member asked, and the AC4 example against the same, which redirects with "Event was successfully created."
- ::V4:: `mise exec -- bin/rspec spec/system/event_form_spec.rb spec/system/event_detail_spec.rb` passes, the AC2, AC3, AC4 and AC5 examples watched failing against the pre-fix form, which has no switch to uncheck
- ::V5:: `mise exec -- bin/rspec spec/styleguide` passes, since `bin/ci` never runs it and the styleguide draws the event form and the roster's sheets
- ::V6:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether the create sheet's off sentence reads right to a manager about to skip the email, nor how the sheet and the alert sit on a phone and a desktop: those are AC6, the owner's look on the screenshots.

## Open questions

None.

## Settled

None yet.
