> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: count active and paused on group cards (#682)

## Approach

The card's info line becomes `GroupsHelper#members_line(active:, paused:)`, which only builds the words from two numbers. It answers on the total first, so a group of one is `1 member` whatever that member's status, then on nobody being paused, then with the split.

`GroupsController#index` counts the members of every card in one query, `Member.current.where(group: @groups).group(:group_id, :status).count`, after the redirect for a member of exactly one group. The result is keyed by group id and status name, checked on two groups in the test database, and a status nobody holds has no key, so the index reads each count with a default of zero and hands the card both as locals.

The styleguide draws the same card with its own strict locals. It has already loaded the group's members, so it counts them in Ruby and adds no query.

The next event leaves the card, so `featured_event_line`, its two constants and their specs go. `Group#featured_event` stays for the group home, and its comments stop naming the groups list. `Group#current_members` stays too, since the group home asks it whether the member is alone.

## Specs

Each criterion is proven at one layer, and every example compares the whole line, because `1 member` is also how the card on `main` begins.

- **`spec/requests/groups_spec.rb`** proves AC1 and AC4 on the rendered card, with two groups of different sizes so one card cannot show the other's count. It also proves N3: the page counts members once, however many cards it draws. The two examples that read the old line are replaced.
- **`spec/helpers/groups_helper_spec.rb`** proves AC2 and AC3, which are wording alone.

## Steps

- ::S1:: Add `members_line` to `app/helpers/groups_helper.rb`, count the members in `app/controllers/groups_controller.rb`, draw the line in `app/views/groups/_group.html.erb` from the locals `app/views/groups/index.html.erb` passes, and pass the counts through `app/views/styleguides/show.html.erb` and `app/views/styleguides/app_partials/_group_cards.html.erb`, with the specs for AC1 to AC4 and N3.
- ::S2:: Remove `featured_event_line`, `NOTHING_SCHEDULED` and `HAPPENING_NOW` from `app/helpers/groups_helper.rb` with their specs, and reword the comments on `Group#featured_event` in `app/models/group.rb`.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-26_GHI-682_count-active-paused-on-cards.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-26_GHI-682_count-active-paused-on-cards.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/requests/groups_spec.rb spec/helpers/groups_helper_spec.rb` passes. The AC1, AC4 and N3 examples are seen failing against the `app/` of `main`. AC4 is also seen failing with the card's active count taken from `group.members.count`, AC2 with the `all active` branch dropped from `members_line`, and AC3 with its branch for one member dropped.
- ::V4:: `mise exec -- bin/rspec spec/requests/styleguides_spec.rb spec/styleguide` passes on a freshly built stylesheet, since `bin/ci` never runs `spec/styleguide`. It is seen failing with the counts left out of `app/views/styleguides/app_partials/_group_cards.html.erb`.
- ::V5:: `capped -p mise exec -- bin/ci` passes, browser suite included, on whichever group `capped status` names free

No gate judges how the longer line reads on a phone. The screenshots posted after the review round show that.

## Open questions

None.

## Settled

None yet.
