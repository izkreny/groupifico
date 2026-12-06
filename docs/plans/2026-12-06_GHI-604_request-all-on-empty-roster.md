> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: add request all to an empty roster (#604)

## Approach

The offer rule lives in one `Event` predicate beside `anyone_left_to_reserve?`, `empty_list_to_request?`: open to answers, no registration at all (N3, so a paused member's spot keeps the list non-empty), and an active member left to reserve. The roster's `app/views/events/_list_filling.html.erb` reads it with `may_fill` and draws "Request response from all active members" after Reserve; on an empty list the existing Request button is never drawn, since nobody holds a spot, so the row stays two buttons. A reader who may fill is always an active member, so AC3's "no active members" clause is unreachable on screen and proven in the model spec only.

The press is a new singular resource, `resource :list_filling, only: :create, module: :events`, named for the form's "Fill the list" and its `list_filling` attribute. `Events::ListFillingsController` (new) authorizes the registering row exactly as its two siblings do, sets `list_filling` to `"request"` and calls `Event#fill_list`, so the press reaches the form's own transaction (N1, AC4), then redirects to the event with "N responses requested.", the wording `Events::ResponseRequestsController` uses. `fill_list`'s request branch already returns the requested count, which nothing read until now.

A press whose offer has lapsed (somebody joined the list, the event closed, or a direct POST) runs `fill_list` all the same and reports its count, "Nobody was left to request a response from." at zero, mirroring `Events::ReservationsController`, which checks no event status either.

The new label has never been measured against the 36rem breakpoint and the 284px share #584 sized for "Request response for every reserved spot". S3 measures it in Chromium; where it fits, the empty-roster pair shares one line on a desktop as #584's pair does, and the partial's WHY names the wider label if this one is it. Where it does not fit, the handoff says so as a finding rather than moving the breakpoint, which #584's pair shares.

## Steps

- ::S1:: Add `Event#empty_list_to_request?` with its model examples in `spec/models/event_spec.rb`, and add `Events::ListFillingsController` (new), its route and `spec/requests/events/list_fillings_spec.rb` (new), covering the signed-out, non-member, no-role, members-administrator and paused-administrator refusals, the press (AC2: every active member reserved, each response requested and mailed, redirect and notice), the zero notice, and AC4 forced by a `Registration` update callback that raises once the reserves have landed, after the `racing_on` precedent in `spec/requests/events_spec.rb`, asserting no registration and no mail remain; one `feat:` commit
- ::S2:: Draw the button in `app/views/events/_list_filling.html.erb` and update the sentences the change makes false: the partial's own comments, `fill_list`'s WHY, the controller comment in `Events::ResponseRequestsController` if it names the roster's offers, the `response_requested` description in `StyleguidesHelper` and the `_labelled_buttons` styleguide sample; add the roster examples to `spec/requests/events_spec.rb` (AC1 order after Reserve; AC3's non-empty list, closed event and no-role reader; N3's paused-only list), each absence anchored by something the same example still sees drawn; one `feat:` commit
- ::S3:: Measure the new label headless, then add the empty-roster examples to `spec/system/event_detail_spec.rb`: the press landing on the event screen with its notice, the pair on one line on a desktop and stacked full width on a phone, in light and dark, with border contrast and `be_accessible`; adjust the partial's WHY if the measured widest label changes; one `feat:` commit

Every example that proves a criterion carries a `GHI-604 AC{n}` comment on one line, one per criterion it proves.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-06_GHI-604_request-all-on-empty-roster.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-06_GHI-604_request-all-on-empty-roster.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/models/event_spec.rb` passes, the new `empty_list_to_request?` examples each watched failing on its own mutation: dropping `registrations.empty?` (the paused-only list), dropping `open_to_answers?` (the concluded event) and dropping `anyone_left_to_reserve?` (the group with no active members)
- ::V4:: `mise exec -- bin/rspec spec/requests/events/list_fillings_spec.rb` passes, watched failing before the route exists, and the AC4 example watched failing on the mutation where the controller calls `reserve_all_active_members` and `request_all_responses` itself rather than `fill_list`
- ::V5:: `mise exec -- bin/rspec spec/requests/events_spec.rb` passes, the AC1 example watched failing against S1's partial, and each AC3 and N3 absence, which passes on S1's partial since the label is not drawn yet, watched failing on the mutation drawing the new button whenever `anyone_to_reserve` holds
- ::V6:: `mise exec -- bin/rspec spec/system/event_detail_spec.rb` passes after `bin/rails tailwindcss:build`, the new examples watched failing against S1's partial, which draws no new button
- ::V7:: `mise exec -- bin/rspec spec/styleguide` passes, since `bin/ci` never runs it and S2 changes a styleguide sample
- ::V8:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether the pair reads well on a desktop and a phone, nor whether the notice reads right after the press: those are the owner's look, on the screenshots.

## Open questions

None.

## Settled

None yet.
