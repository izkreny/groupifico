> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: remove the next up card's request button (#603)

## Approach

The card's "Request responses" block in `app/views/events/_next_up.html.erb` goes, with its Frame 4n comment, and the card keeps the event's facts, its counts and the member's own answer. Nothing else on the card read the block's conditions, and the home's counts already load `registrations`, so no preload changes.

Every place AC3 names goes with it: the five "Request responses" examples in `spec/requests/groups_spec.rb`, the two in `spec/system/group_home_spec.rb` with their Frame 4n comment, the `btn btn-sm` "Request responses" line in `app/views/styleguides/components/_labelled_buttons.html.erb`, and the card in the class comment of `Events::ResponseRequestsController` and in the `response_requested` description of `StyleguidesHelper`. The removed plain-member example's other assertion, "No responses requested yet · 1 on the list", is already made by the example above it in the same file.

N2: `redirect_back_or_to` stays, because the styleguide renders the live `events/roster` with its list filling buttons, so the roster is still pressed from two pages, and every other roster action (`Events::ReservationsController`, `Events::RosterOrdersController`, `RegistrationsController`, `Registrations::ResponseRequestsController`) redirects back the same way. Its WHY comment goes rather than being reworded, as `Events::ReservationsController` makes the same call without one. The request spec "returns to the page it was pressed on" goes too: it exists for the card, naming the group home in its comment and using it as the referer, and its sibling `spec/requests/events/reservations_spec.rb` asserts no referer either.

AC2 is already proved by "requests a response for every reserved spot and lands back on the event" in `spec/system/event_detail_spec.rb` and by the request spec that asserts the redirect to the event, neither of which this branch touches.

## Steps

- ::S1:: Remove the button and every mention AC3 names, as one `feat:` commit: the block and its comment in `app/views/events/_next_up.html.erb`, the seven examples in `spec/requests/groups_spec.rb` and `spec/system/group_home_spec.rb`, the referer example in `spec/requests/events/response_requests_spec.rb`, the sample line in `app/views/styleguides/components/_labelled_buttons.html.erb`, the WHY comment in `Events::ResponseRequestsController` and its class comment rewritten to the roster alone, and "and Request responses" in `StyleguidesHelper`'s `response_requested` description

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-06_GHI-603_remove-next-up-request-button.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-06_GHI-603_remove-next-up-request-button.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/requests/groups_spec.rb spec/requests/events/response_requests_spec.rb spec/requests/events_spec.rb` passes; no example is added, so there is no seen-red run to make
- ::V4:: `mise exec -- bin/rspec spec/system/group_home_spec.rb spec/system/event_detail_spec.rb` passes after `bin/rails tailwindcss:build`
- ::V5:: `mise exec -- bin/rspec spec/styleguide` passes, since `bin/ci` never runs it and the branch changes a sample on that page
- ::V6:: `mise exec -- bin/ci` passes, browser suite included

AC1 is an absence, proved by reading the card's partial and by the Before/After screenshots, not by a gate: per the removal rule, no spec asserts that the button is gone.

## Open questions

None.

## Settled

- ::Q1:: Should the card's tally keep changing shape with its list? Settled by the owner on 2026-12-06, after the review round: no, and #603 now carries AC4 to AC7 for it. "Who's coming?" and every tag always draw, the reserved tag holding the whole list while nobody has been asked and every tag 0 on an empty list, on the card, the To do row and the event screen's summary alike, with the To do row still led by its words as #527 settled. This adds a second step: `app/views/events/_counts.html.erb` draws the one shape, `app/views/events/_row.html.erb` drops its `event.registrations.any?` gate, both comments follow, and the specs asserting "No responses requested yet" or a To do row with no line assert the tags instead, each watched failing on the first step's views, with `spec/system/events_list_spec.rb` joining the system gates.
