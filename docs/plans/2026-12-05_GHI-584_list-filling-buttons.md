> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: rework the roster's list filling buttons (#584)

## Approach

The roster's two buttons move unchanged into `app/views/events/_list_filling.html.erb` (new) first, a refactor commit with every existing spec green and untouched, so the renames and the layout land as behaviour changes on a partial that already exists (N3).

The renames follow the issue's lists: the roster labels (AC1), every mention AC2 names, plus the comment at the top of `app/controllers/events/reservations_controller.rb`, the comment in `spec/system/group_home_spec.rb` and the `request_the_rest` selector helper in `spec/system/event_detail_spec.rb`, which all name a button by its old label. The form's reserve option takes the roster's label (AC4) and its request option stays as it is. AC5 changes the reservation notice, `registration_status_label` and the active-change sentence of `status_change_removal_body`; the "takes its place between the changes" hint in `MembersHelper` is a different place and stays, and so does every spec description or comment that calls a reserved registration a held place (N5).

The row copies `shared/_form_actions`' container query without its reverse (N4): the partial is its own `@container`, a `flex-col` stack that turns into a row at `@[36rem]` with each form taking an equal share and each button `w-full` inside it, since `button_to` makes the forms the flex children. 36rem is measured in Chromium with Commissioner loaded: the wider label, Request, draws 278.6px, so two equal buttons and the 8px gap need 565.3px, and the event screen's widest roster row is 576px, so one line shows only on a screen of 640px or more and every phone stacks. A lone button fills the row in both layouts.

At a 320px phone the roster row is 256px, narrower than either label at 267.4px and 278.6px, so a stacked button lets its label wrap onto a second line and grows to hold it rather than clipping it; the copy is the issue's and stays whole.

## Steps

- ::S1:: Move the roster's button row into `app/views/events/_list_filling.html.erb` (new) and render it from `app/views/events/_roster.html.erb`, markup unchanged, as a `refactor:` commit with no spec touched
- ::S2:: Rename the labels per AC1, AC2, AC4 and AC5: `app/views/events/_list_filling.html.erb` (new), `app/views/events/_form.html.erb`, both styleguide samples, the two `StyleguidesHelper` descriptions, the comments in `Event`, `Events::ReservationsController` and `Events::ResponseRequestsController`, the strings in `Events::ReservationsController`, `RegistrationsHelper` and `MembersHelper`, and every spec that names a button or asserts one of those strings, the contrast measurement and `request_the_rest` included, as one `feat:` commit
- ::S3:: Lay out the row per AC3 in `app/views/events/_list_filling.html.erb` (new): the `@[36rem]` container query, equal shares, `w-full` buttons, wrapping labels at 320px, and a WHY comment saying why it copies `shared/_form_actions` rather than rendering it; add the layout examples to `spec/system/event_detail_spec.rb`, each carrying a `WHY: GHI-584 AC3` comment, as one `feat:` commit

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-05_GHI-584_list-filling-buttons.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-05_GHI-584_list-filling-buttons.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/requests/events_spec.rb spec/requests/events/reservations_spec.rb spec/helpers/registrations_helper_spec.rb spec/requests/members/status_changes_spec.rb` passes, every rewritten expectation first watched failing against S1's views and helpers, which still draw the old labels and strings
- ::V4:: `mise exec -- bin/rspec spec/system/event_detail_spec.rb spec/system/event_form_spec.rb` passes after `bin/rails tailwindcss:build`, the renamed examples first watched failing against S1's views; the one-line example at `ViewportHelper::DESKTOP` and the full-width stacked example at `ViewportHelper::MOBILE`, each in light and dark, watched failing against S2's `flex-wrap` row, which draws both buttons at their own widths; the Reserve-first order in both layouts watched failing on the mutation `flex-col-reverse @[36rem]:flex-row-reverse`, since S2 already puts Reserve first; and the 320px example, which asserts each label sits inside its button, watched failing against S2's row, where the labels overflow
- ::V5:: `mise exec -- bin/rspec spec/styleguide` passes, since `bin/ci` never runs it and AC2 changes both button samples
- ::V6:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether the two-line buttons on a 320px phone read well, nor whether the one line on a desktop looks balanced: those are the owner's look, on the screenshots.

## Open questions

None.

## Settled

None yet.
