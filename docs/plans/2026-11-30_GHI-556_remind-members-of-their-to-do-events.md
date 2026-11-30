> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: remind members of their to do events (#556)

## Approach

`EventsController#index` builds its `Event::Filter` from three policy answers written inline. Those three move, unchanged, into `event_filter(group, member, params)` on a new controller concern, `app/controllers/concerns/event_filtering.rb` (new), which `ApplicationController` includes, so the events list and the layout build the filter through one method and cannot disagree (N1, AC6). The same concern adds `to_do_count(group, member)`, exposed with `helper_method`: `event_filter(group, member, scope: "to_do").apply(group.events).count`, which is the To do tab's own query with no filter on. It counts off `group.events` rather than `authorized_scope`, because a call from the layout would bump the counter `verify_authorized_scoped` reads and let an index that forgot to scope pass, and `EventPolicy`'s relation scope adds nothing here: it keeps the user's current groups, and the member is a current membership of this one. A paused member gets three refusals, so `waiting_on_member` answers `events.none` and the count is 0.

The layout draws `layouts/_to_do_reminder.html.erb` (new) inside the flash's `px-4 pt-3` slot, after the flash, only when it has a persisted `group` (N2, N3). The member comes from the layout's own `memberships`, already loaded for the switcher, because `Current.member` is nil on every screen `GroupsController` serves, the group home among them; every screen this layout draws with a persisted group is behind a membership pre-check or reads `current_groups`, and the join and invitation screens use the `entry` layout, so that membership is always there. The partial draws `shared/alert` with `kind: :info`, `role: "status"` and no `dismissible`, only when the count is positive (AC1, AC3, AC5). Its text is a sentence and a trailing link beneath it: "2 events are waiting on you." and "View To do", leading to `group_events_path(group, scope: "to_do")` (AC1, AC2); the number shown passes through `count_label`, so it stops at 99+ like every other count, while "event is" or "events are" agrees with the integer. `app/views/events/index.html.erb` sets `content_for :hides_to_do_reminder` when `@filter.tab == "to_do"`, and the layout skips the partial, and its query, whenever that is set, so the tab never repeats itself, filters on or off (AC4).

### Why the copy reads that way

Mobbin's closest screens state a count in a plain sentence and put the action after it rather than inside it: [Stripe](https://mobbin.com/screens/dc82d8b3-d189-4482-9860-79e81bdb9cbc) shows "2 required tasks are overdue." with a trailing "View tasks" and no close button, and [Turo](https://mobbin.com/screens/0995e86e-fb06-4ce3-bcd7-bbbff597d98e) ends its banner on "See details". "View To do" names the tab the link opens, in that tab's own words.

### A stopgap

The partial's header comment says it is a stopgap that #147's notifications replace, so it is removed when #147 ships (N4).

## Steps

- ::S1:: Refactor, its own commit: add `app/controllers/concerns/event_filtering.rb` (new) holding `event_filter(group, member, params)` with the three policy answers moved from `EventsController#index` and their `WHY:` comment with them, include it in `ApplicationController`, and have `index` call `event_filter(@group, Current.member, params)`; `spec/requests/events_spec.rb` passes unchanged
- ::S2:: Add `to_do_count(group, member)` to the concern as a `helper_method`, add `app/views/layouts/_to_do_reminder.html.erb` (new), render it from `app/views/layouts/application.html.erb` after the flash unless `content_for?(:hides_to_do_reminder)`, and set that from `app/views/events/index.html.erb` on the To do tab
- ::S3:: In `spec/requests/groups_spec.rb`, under the group home, add a `describe "the To do reminder"` with: an active member asked for a response sees "1 event is waiting on you." headed `# WHY: GHI-556 AC1.`; the link's `href` is the group's To do URL, headed `# WHY: GHI-556 AC2.`; the reminder carries no `aria-label="Dismiss"` button, headed `# WHY: GHI-556 AC3.`; a member with nothing waiting sees no reminder, headed `# WHY: GHI-556 AC5.`; and AC6's count for an events administrator (every To do event of the group), an event's manager (the ones they manage plus their own question) and a member holding no role (their own question only), each on the same group with events waiting on whoever runs them, headed `# WHY: GHI-556 AC6.`, plus a paused member asked for a response seeing none, headed `# WHY: GHI-556 N1.`
- ::S4:: In `spec/requests/events_spec.rb`, add examples finding the reminder on the event screen and on the Upcoming list, headed `# WHY: GHI-556 AC1.`, and none on To do, with and without a category filter on, headed `# WHY: GHI-556 AC4.`
- ::S5:: In `spec/requests/members_spec.rb`, add an example finding the reminder on the members list, headed `# WHY: GHI-556 AC1.`
- ::S6:: In `spec/requests/groups_spec.rb`, under a member of two current groups, add an example finding no reminder on the group list, and in `spec/requests/user_profiles_spec.rb` one finding none on the profile screen, each for a member asked for a response and headed `# WHY: GHI-556 N3.`
- ::S7:: In `spec/system/group_shell_spec.rb`, add an example where a member asked for a response sees the reminder paint on the group home, follows "View To do", lands on To do with the reminder gone, with `be_accessible` on both screens, headed `# WHY: GHI-556 AC2.`

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-11-30_GHI-556_remind-members-of-their-to-do-events.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-11-30_GHI-556_remind-members-of-their-to-do-events.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/requests/events_spec.rb` passes on S1's commit before any S2 change, the refactor's proof that the list behaves as before
- ::V4:: `mise exec -- bin/rspec spec/requests/groups_spec.rb spec/requests/events_spec.rb spec/requests/members_spec.rb spec/requests/user_profiles_spec.rb` passes, with S3's AC1, AC2 and AC6 examples, S4's and S5's AC1 examples seen failing on the pre-fix layout, which draws no reminder; AC6's also seen failing on `to_do_count` passing `may_edit: true` whatever the member; S3's AC3 example on the partial passing `dismissible: true`; S3's AC5 example on the partial drawing whatever the count; S3's N1 example on `event_filter` passing `may_answer: true` whatever the member; S4's AC4 examples on the layout ignoring `:hides_to_do_reminder`; S6's examples on the layout drawing the reminder for the user's first current membership's group when it has no group of its own
- ::V5:: `mise exec -- bin/rspec spec/system/group_shell_spec.rb` passes, with S7's example seen failing on the pre-fix layout
- ::V6:: `mise exec -- bin/rubocop app/controllers spec/requests spec/system/group_shell_spec.rb` exits 0, and `node_modules/.bin/herb-lint --ignore-disable-comments app/views/layouts app/views/events/index.html.erb` exits 0
- ::V7:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether the reminder above every screen's content reads as a nudge or as noise on a phone, which is the owner's to judge on screen.

## Open questions

None.

## Settled

- ::Q1:: Should the reminder's text fit one line on a phone, and how should it read? Settled by the owner in the terminal: the text reads "1 event needs your attention." or "2 events need your attention.", ending on a period, and the whole sentence is the link to To do, with no separate "View To do". AC7 on #556 holds it to one line at 390px wide, even at 99+, asserted in `spec/system/group_shell_spec.rb` by the link drawing a single line box.
- ::Q2:: Should the sentence open on its number, and which screens show the reminder? Settled by the owner in the terminal: it reads "You have N events in To do." or "You have 1 event in To do.", since "Note:" in front wrapped at 99+, and only the group's home screen shows it. #556's AC1, AC4, N2 and N3 say so, the count moves into `GroupsController#show`, and the layout's slot and the To do tab's opt-out go.
