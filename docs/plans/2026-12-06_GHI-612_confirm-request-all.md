> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: confirm before requesting roster responses (#612)

## Approach

The roster's "Request response for every reserved spot" in `app/views/events/_list_filling.html.erb` moves behind a dialog, built the way `app/views/events/_request_again.html.erb` builds Send again (N1): the button stays an ordinary `button_to` posting to `group_event_response_request_path`, wrapped with its dialog in `shared/confirm_scope`, and the dialog's primary submits that same form by its id. `Events::ResponseRequestsController`, its route and `Event#request_all_responses` stay as they are, so AC3's redirect and "N responses requested." notice are unchanged by construction. With JavaScript off the button posts on the first press, as Send again does.

The count comes from one public `Event` reader beside `anyone_left_to_request?`, counting the private `active_members_reserved_registrations` that `request_all_responses` moves (N2), so the sheet's number and what the confirm sends read one set. The partial reads it only inside its `anyone_to_request` branch, where `open_to_answers?` has already held; `anyone_left_to_request?` itself is not touched.

The copy follows the shipped "Ask Carla Duke again?" and what bulk-send confirmations on Mobbin do (PayPal's "Send a reminder?" with an email line, Calendly's "Send 2 emails"): the title "Ask 3 members for a response?", a body saying each active member holding a reserved spot gets an email asking for their response, Close as the secondary and "Send 3 requests" as the primary, each count pluralized so one member reads "Ask 1 member" and "Send 1 request".

Wrapping the form in `shared/confirm_scope` makes the wrapper, not the form, the row's flex child, so the scope takes the row's share through its `classes:` local; the existing 284px and 326px layout examples are the gate that the row did not move. The empty roster's "Request response from all active members" (N3) and the Next up card's "Request responses" are left alone, outside this issue.

## Steps

- ::S1:: Add the public count reader to `app/models/event.rb` with its examples in `spec/models/event_spec.rb`, on a fixture where a naive count differs: two active members holding reserved spots, a paused member holding one, and an active member whose response is already requested, so the reader answers 2; one `feat:` commit
- ::S2:: Put the button behind the dialog in `app/views/events/_list_filling.html.erb`, keyed on `dom_id(event, :request_all)`, and update the sentences the change makes false: the partial's own WHY on `button_to` making the forms the row's children, the comment on `Event#anyone_left_to_request?`, and the controller comment in `Events::ResponseRequestsController` if it describes the roster press; add the AC2 example to `spec/requests/events_spec.rb`, the drawn sheet saying "Ask 2 members for a response?" on the S1 fixture; one `feat:` commit
- ::S3:: In `spec/system/event_detail_spec.rb`, turn "requests a response for every reserved spot and lands back on the event" into the AC3 example (press, then Send in the dialog, landing on the event with "1 response requested."), and add AC1 (the press opens the dialog, `be_accessible` with it open, and after Close and a reload every status is unchanged and no mail was enqueued) and AC4 (Close, Escape and the backdrop each close it, nothing changed); keep every layout example green unchanged; one `feat:` commit

Every example that proves a criterion carries a `GHI-612 AC{n}` comment on one line, one per criterion it proves.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-06_GHI-612_confirm-request-all.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-06_GHI-612_confirm-request-all.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/models/event_spec.rb` passes, the count examples watched failing on the mutation counting every reserved registration rather than the active members' (the paused member's spot) and on the mutation counting `registrations` whatever their status (the requested row)
- ::V4:: `mise exec -- bin/rspec spec/requests/events_spec.rb` passes, the AC2 example watched failing against the pre-fix partial, which draws no sheet
- ::V5:: `mise exec -- bin/rspec spec/system/event_detail_spec.rb` passes after `bin/rails tailwindcss:build`, the AC1, AC3 and AC4 examples watched failing against the pre-fix partial, whose press posts at once and opens no dialog, and every existing list filling layout example passing unchanged
- ::V6:: `mise exec -- bin/rspec spec/styleguide` passes, since `bin/ci` never runs it and the styleguide renders the roster
- ::V7:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether the sheet's wording reads right to a member about to ask a whole list, nor how it sits on a phone and a desktop: those are the owner's look, on the screenshots.

## Open questions

None.

## Settled

None yet.
