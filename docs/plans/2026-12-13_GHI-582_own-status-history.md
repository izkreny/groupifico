> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: let a member see their own status history (#582)

## Approach

Per N1, `Member::StatusChangePolicy#index?` becomes `own? || membership.can_manage?(:members)`, where `own?` is `record.member_id == membership.id`, the way `RegistrationPolicy#own?` gives every member their own answer. `index?` stays outside `ApplicationPolicy::WRITE_RULES`, so a paused member keeps their own history (AC1). The write rules are not touched, and the partial already asks `create?` and `edit?` before it draws Add or a pencil, so a member with no role reads their history with no controls (AC3). An invited member never reaches the rule, since the status pre-check refuses them first.

Per N2, `docs/AUTHORIZATION.md` gets a members row of its own, "See their own status history and who made each change", marked in every column. The existing row keeps its marks (AC2, AC4).

The desktop table's "Updated by" cell loses `text-muted`, while the phone timeline's line stays muted (AC5).

A member with no role can now meet an updater who has since left, whose page answers them `404`. So each updater name in the history is linked only where `allowed_to?(:show?, change.updater)`, and drawn as plain text otherwise. That is the precedent `EventsHelper` sets for an event's "Managed by" and "Created by" names. No criterion asks for it, so it is posted on the PR as a divergence for the owner to keep or drop.

## Steps

- ::S1:: `feat:` `Member::StatusChangePolicy#index?` grants a member's own history and its header comment says so. `spec/policies/member/status_change_policy_spec.rb` describes `index?` on the actor's own history: it succeeds for a member holding no role, an owner, an administrator, an events administrator, a members administrator and a paused member holding no role, and it fails for a member holding no role on another member's history, which already exists. It also describes `create?`, `update?` and `destroy?` on the actor's own change: they fail for a member holding no role and for an events administrator, and succeed for a members administrator. The spec's header comment names both rows (AC1 to AC4).
- ::S2:: `feat:` `spec/requests/members_spec.rb` examples on `GET` show with `tab: "status_history"`, each for the actor's own page. A member holding no role, an owner, an administrator, an events administrator, a members administrator and a paused member each get the history's rows. A member holding no role gets no Add status change and no pencil. The existing examples where a member holding no role and an events administrator read another member's page with no history stay as AC2's proof (AC1 to AC4).
- ::S3:: `feat:` `app/views/members/_status_history.html.erb` drops `text-muted` from the table's "Updated by" cell, links each updater only where `allowed_to?(:show?, change.updater)`, and its header comment names who reads it. A `spec/requests/members_spec.rb` example shows a member holding no role an updater who has left, unlinked, on their own history (AC5, divergence).
- ::S4:: `test:` `spec/system/member_detail_spec.rb`: a member holding no role opens their own Status history on a desktop. The updater's name reads in the computed colour of the From date beside it, and the page has no accessibility violations (AC1, AC5).
- ::S5:: `docs:` `docs/AUTHORIZATION.md` gets the members row "See their own status history and who made each change", marked in every column and aligned with the table (AC4).

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-13_GHI-582_own-status-history.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-13_GHI-582_own-status-history.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/policies/member/status_change_policy_spec.rb` passes. The own-history `index?` cells for a member holding no role, an events administrator and a paused member must be watched failing on the pre-fix rule. The other-member `index?` cell, which passes pre-fix, must be watched failing with `index?` answering `true`. The own-change write cells, which pass pre-fix, must be watched failing with `own? ||` added to `create?`, `update?` and `destroy?`.
- ::V4:: `mise exec -- bin/rspec spec/requests/members_spec.rb` passes. The own-history examples for a member holding no role, an events administrator and a paused member must be watched failing on the pre-fix code. The read-only example must be watched failing pre-fix, since it asserts a history that is drawn. The unlinked-updater example must be watched failing with the `show?` check removed.
- ::V5:: `mise exec -- bin/rspec spec/system/member_detail_spec.rb` passes. The S4 example must be watched failing on the pre-fix code, and failing again with only `text-muted` put back on the cell.
- ::V6:: `mise exec -- bin/rspec spec/styleguide` passes, since the styleguide draws the same partial and `bin/ci` never runs that directory.
- ::V7:: `mise exec -- bin/ci` passes, browser suite included.

AC4's prose half is checked by reading `docs/AUTHORIZATION.md` against the criterion. No gate sees whether an unlinked updater reads as plain to a member holding no role; the screenshots after the review round show it.

## Open questions

None.

## Settled

None yet.
