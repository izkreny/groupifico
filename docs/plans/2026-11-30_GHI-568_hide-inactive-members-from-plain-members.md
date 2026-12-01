> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: hide inactive members from plain members (#568)

## Approach

`MemberPolicy` answers an inactive member the way it answers an invited one, minus the write refusal. A new pre-check, `conceal_inactive_members!`, sits beside `conceal_invited_members!` (N1): on an inactive record it returns for a member `can_manage?(:members)` admits, the `oversee?` columns, and answers everybody else `404` with `details[:not_found]`, on every rule. The relation scope leaves out `inactive` beside `invited` for the same columns, so the scope and the page agree; `Member::Filter` already drops the Inactive tab for everybody else, so no list changes on screen.

### Why the writes stay open to the overseers

The invited pre-check also refuses every write to the overseers, because leaving `invited` is the invitee's own Join. Leaving `inactive` is a status change written on the member form or the status history, which is how an overseer brings a member back, so an inactive member keeps every rule the members table already gives the three columns. A paused overseer still loses the writes to `verify_active_membership!`, which runs first.

### Why the pre-check asks `can_manage?(:members)` rather than `oversee?`

It is the same predicate `oversee?` returns and the one `conceal_invited_members!` already asks, and a pre-check calling a rule through `check?` would record that rule's own failure reason under the wrong one.

### The credits line

`EventsHelper#event_credits` asks `allowed_to?(:show?, member)` for each name (N2). A member it admits gets the link as today; anybody else gets the same `trimmed` name in a `span`, keeping its `title` and the `7ch` cap, so the line still fits at 390px. The roster stays as it is (N3). `events/_event.html.erb` renders once per page, on the event screen and the styleguide, so the two lookups cost two membership reads and never one per row.

### The helper spec's authorization context

The helper spec's controller is `ActionView::TestCase::TestController`, which Action Policy wires to a `current_user` it does not have, so `allowed_to?` raises there. A support file gives it the context `ApplicationController` declares, `authorize :user, through: -> { Current.user }`, and each `#event_credits` example sets `Current.session` to a real session of its member, which is what `sign_in_as` does first. Nothing is stubbed: probed on this branch, `allowed_to?` answers through the real policy and `Current` is reset between examples.

## Steps

- ::S1:: In `app/policies/member_policy.rb`, add `pre_check :conceal_inactive_members!` after the invited one, refusing an inactive record with the `404` to whoever `can_manage?(:members)` does not admit, with a `WHY:` comment on the open writes; leave `inactive` out of the relation scope beside `invited`, and say so in the scope's comment
- ::S2:: In `spec/policies/member_policy_spec.rb`, a `describe "an inactive member"` beside the invited one: `show?` refused for a member holding no role and for an events administrator, headed `# WHY: GHI-568 AC1.`; `show?` granted to an owner, an administrator, a members administrator and a paused members administrator, and `update?` granted to a members administrator, headed `# WHY: GHI-568 AC2.`; the relation scope hiding the inactive member from the first two and listing them to the overseers; and `show?` granted to a member holding no role on a paused member, who stays in their scope, headed `# WHY: GHI-568 AC4.`
- ::S3:: In `spec/requests/members_spec.rb`, under `GET /groups/:group_id/members/:id`: a member holding no role and an events administrator each get `404` on an inactive member's page, headed `# WHY: GHI-568 AC1.`; a members administrator opens it, headed `# WHY: GHI-568 AC2.`
- ::S4:: In `app/helpers/events_helper.rb`, `event_credits` links a name only where `allowed_to?(:show?, member)`, and draws the trimmed name in a `span` otherwise, with its `WHY:` comment saying so; preload what the policy reads where the event screen raises a lazy load, never `strict_loading!(false)`
- ::S5:: Add `spec/support/helper_authorization.rb` (new), giving the helper spec's controller `ApplicationController`'s authorization context, with a `WHY:` comment; and in `spec/helpers/events_helper_spec.rb`, each `#event_credits` example sets `Current.session` for a member of the event's group
- ::S6:: In `spec/requests/events_spec.rb`, under `GET /groups/:group_id/events/:id`: for a member holding no role, an inactive manager's name is plain text while an active creator's stays a link, headed `# WHY: GHI-568 AC3, AC4.`; for a members administrator, the inactive manager's name stays a link, headed `# WHY: GHI-568 AC3.`
- ::S7:: In `docs/AUTHORIZATION.md`, the Members table's first row reads "See the member list and each current member's details" and the second "See who has left, not joined yet or not signed in yet, and their details", and a paragraph beside the invited member's says who sees an inactive member, that everybody else gets the `404`, and that the overseers keep their writes on one

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-11-30_GHI-568_hide-inactive-members-from-plain-members.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-11-30_GHI-568_hide-inactive-members-from-plain-members.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/policies/member_policy_spec.rb` passes, with S2's AC1 examples, `show?` and scope alike, seen failing on `main`'s policy; S2's AC2 examples seen failing on the pre-check mutated to drop its `can_manage?(:members)` return; S2's AC4 examples seen failing on the pre-check and the scope mutated to catch `paused` as well as `inactive`
- ::V4:: `mise exec -- bin/rspec spec/requests/members_spec.rb` passes, with S3's AC1 examples seen failing on `main`'s policy and S3's AC2 example seen failing on the pre-check mutated to drop its `can_manage?(:members)` return
- ::V5:: `mise exec -- bin/rspec spec/requests/events_spec.rb spec/helpers/events_helper_spec.rb` passes, with S6's plain-text half seen failing on `main`'s helper, and S6's link halves, the active creator's and the members administrator's, seen failing on `event_credits` mutated never to link
- ::V6:: `mise exec -- bin/rubocop app/policies app/helpers spec/policies spec/requests spec/helpers spec/support` exits 0
- ::V7:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether the trimmed name in a `span` lines up with the linked one beside it on a phone; that is the owner's look at the screenshots.

## Open questions

None.

## Settled

None yet.
