> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: request responses without email (#642)

## Approach

An `email:` keyword, `true` by default, threads from the two roster controllers through `Event#fill_list` and `Event#request_all_responses` to `Registration#request_response`, which moves the place exactly as today and only skips the mailer when it is `false` (N2). The new event form's `fill_list` call and `Registration#request_response_again`, the roster row's Send again (N5), are not touched, so both keep emailing.

The switch is a checkbox in `app/views/events/_request_sheet.html.erb`, above the body as prototype B places it, posting through `form="#{id}_form"` with the trigger's `button_to` form, a hidden `email=0` ahead of it as Rails' `check_box` draws one. The controllers read `params[:email] != "0"`, so a request carrying no `email` at all, which is what the trigger posts with JavaScript off and the sheet never opened, still emails (AC7). Both sentences and both button labels are drawn server-side, and a small `email_switch_controller.js` (new) toggles `hidden` between them on `change` and on `connect`, so a page restored by Back with the switch off reads right. The off button keeps the `response_requested` paper plane, the state the press puts every place in, rather than prototype B's check-in-box glyph, which `IconsHelper::ICONS` has no meaning for.

The copy is prototype B's for the empty list's sheet; the reserved spots' sheet, which B does not draw, mirrors it as "Every active member holding a reserved spot is asked, and the event shows on their To do. Nobody gets an email." A request with the switch off and a count above zero redirects with an `info` flash carrying a hash, as `flash_message` already carries a link: the lead "2 responses requested.", the text "Nobody was emailed, so share the To do link instead." and the To do tab's full URL, `group_events_url(group, scope: "to_do")`, which `layouts/_flash` draws as prototype D with an outline `btn-sm` copy button on `app/javascript/controllers/clipboard_controller.js`; a count of zero keeps today's "Nobody was left to request a response from." notice. Both controllers build the flash in one concern, `app/controllers/concerns/response_request_notice.rb` (new), replacing the twin `requested_notice` methods they carry now.

AC10 is one unlayered rule in `app/assets/tailwind/application.css` (N6): `.modal-action` wraps in reverse, and each child takes `flex: 1 1 calc(50% - gap / 2)` with `min-width: max-content`, the Close form's button filling its form. Measured in headless Chromium against the built CSS on sheet widths from 272px to 464px: both buttons take equal halves whenever the wider label fits half the row, and the moment it does not the row wraps, primary on top and both full width, which is `shared/_form_actions`' behaviour without a per-caller `fits_at`, so none of the six partials changes.

## Steps

- ::S1:: Add the `email:` keyword to `Registration#request_response`, `Event#request_all_responses` and `Event#fill_list`, updating each WHY that says the request emails the member; examples in `spec/models/registration_spec.rb` and `spec/models/event_spec.rb` that the same members move with and without email and that no mail is enqueued without it (AC3); one `feat:` commit
- ::S2:: Read `email` in `Events::ResponseRequestsController` and `Events::ListFillingsController`, build the notice or the `info` hash in `app/controllers/concerns/response_request_notice.rb` (new), and draw the hash form of `info` in `app/views/layouts/_flash.html.erb`; request examples in `spec/requests/events/response_requests_spec.rb` and `spec/requests/events/list_fillings_spec.rb` for AC3 (same members, no email), AC5 (the alert's text, its Dismiss and its copy button carrying the To do URL), AC7 (no `email` param emails), in `spec/requests/events_spec.rb` for AC4 (the To do tab lists the event for a member asked without email), and in `spec/requests/registrations/response_requests_spec.rb` for AC6 (Send again on a place requested without email emails); one `feat:` commit
- ::S3:: Draw the switch, both sentences and both labels in `app/views/events/_request_sheet.html.erb` with `app/javascript/controllers/email_switch_controller.js` (new), pass each sheet's off sentence from `app/views/events/_list_filling.html.erb`, and add the To do link to the `copy` and `copied` descriptions in `app/helpers/styleguides_helper.rb`; request examples in `spec/requests/events_spec.rb` for AC1 (switch checked, labelled "Ask them by email", on both sheets) and AC2's markup (both sentences and labels, the off pair hidden); one `feat:` commit
- ::S4:: Add the `.modal-action` rule to `app/assets/tailwind/application.css`; a system example in `spec/system/confirm_sheet_spec.rb` measuring a sheet's two buttons side by side at equal widths on a desktop and stacked full width with the primary on top on a 320px phone (AC10); one `feat:` commit
- ::S5:: System examples in `spec/system/event_detail_spec.rb`: AC2 (flipping the switch swaps the sentence and the label live), AC3 and AC5 end to end (off, "Request without email", the info alert, the copy button writing the To do URL to the clipboard as `spec/system/member_detail_spec.rb` reads it back), and AC9 (`be_accessible` with the sheet open and with the alert shown, in organic and organic-dark); one `test:` commit

Every example that proves a criterion carries a `GHI-642 AC{n}` comment on one line, one per criterion it proves.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-08_GHI-642_request-responses-without-email.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-08_GHI-642_request-responses-without-email.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/models/registration_spec.rb spec/models/event_spec.rb` passes, the AC3 examples watched failing against the pre-fix models, which take no `email:` keyword
- ::V4:: `mise exec -- bin/rspec spec/requests/events/response_requests_spec.rb spec/requests/events/list_fillings_spec.rb spec/requests/events_spec.rb spec/requests/registrations/response_requests_spec.rb` passes, the AC1, AC2, AC3 and AC5 examples watched failing against the pre-fix code, the AC4 example on the mutation that returns `true` from `request_response` without moving the place when `email` is false, the AC6 example on the mutation that skips Send again's mail for a place requested without email, and the AC7 example on the mutation that reads a missing `email` as false
- ::V5:: `mise exec -- bin/rspec spec/system/confirm_sheet_spec.rb spec/system/event_detail_spec.rb` passes after `bin/rails tailwindcss:build`, the AC10 example watched failing with the `.modal-action` rule removed, the AC2, AC3 and AC5 examples against the pre-fix sheet, which has no switch, and the AC9 examples on the mutation dropping the switch's label
- ::V6:: `mise exec -- bin/rspec spec/styleguide` passes, since `bin/ci` never runs it and the styleguide renders the roster and its sheets
- ::V7:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether the off sentence reads right to a manager about to skip the email, nor how the sheet and the alert sit against prototypes B and D on a phone and a desktop: those are the owner's look, on the screenshots.

## Open questions

None.

## Settled

None yet.
