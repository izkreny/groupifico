> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Record the tenant model

Issue #620, a spike. Its deliverable is an ADR recording groupifico's tenant model and what was weighed, with the follow-up issue it unblocks opened in the tracker.

## What the record is written from

The model was decided when the project started and was never recorded. The README's "Multi-tenancy is achieved via Groups" line is all there is, and ADR 0006 mentions tenants only in passing. The research in #620's body measured the model against three references, each read in source rather than recalled:

- groupifico itself: `GroupScoped`, `EventScoped`, `Current`, `ApplicationPolicy` and its membership pre-checks, `AddressPolicy`, and the models whose foreign keys cross between group-owned records (`Event`, `Registration`, `Member`)
- 37signals' [Fizzy](https://github.com/basecamp/fizzy), with its path-prefix middleware, `account_id` on every table, and the `activerecord-tenanted` gem it added and then removed
- Chris Oliver's [tenanting](https://github.com/excid3/tenanting) generator: a raising `default_scope` and a generated same-account validation for every scoped `belongs_to`
- the reference Rails corpus: hitobito, Campfire, Writebook, edge Rails, and the real-world-rails collection, where Markus is a near-exact twin of this model and ships the write-side guard groupifico lacks

## What the ADR records

- **The model as it stands.** The group is the tenant and a route segment, and the person is a global `User` who joins many groups through `Member`. `Current.member` is derived per request, never stored, and `ApplicationPolicy`'s pre-checks are the boundary, answering a genuine 404 to anyone without a membership in the record's group. There is one shared database and no `default_scope`. `group_id` sits on the root tables only, and child rows reach their group through parents.
- **Why it fits this domain.** One person sits in several groups, and the groups list, joining and account deletion all span groups. URLs carry their own group, so jobs and mailers need no tenant plumbing. The request's host already carries the brand, per ADR 0006.
- **The alternatives weighed.** Fizzy's mount with an `account_id` on every table, and the convention it relies on. `tenanting`'s raising `default_scope`. Schema or database per tenant, which keeps users per tenant. Each is recorded with the reason it loses here and what it does better.
- **The gap and its remedy.** Nothing in the model guarantees that a group-owned record references only records of its own group: `Event#creator` is validated, `manager` and `address` are filtered only in `EventsController`, and `Registration` checks nothing. The remedy is a model-level validation in the shape of Markus's `courses_should_match`.
- **When to revisit.** The ADR names the triggers that would reopen the decision: per-group export or sharding, realtime broadcasts (whose stream names must then carry the group), or an organisation level above groups.

## Steps

- ::S1:: Write `docs/adr/2026-12-06_tenant-model_0010.md` (new) in the shape of the ADRs beside it, Accepted, carrying the sections above, citing upstream projects by their GitHub URLs
- ::S2:: Open the follow-up #620's D4 asks for: a model-level validation that group-owned records reference only records of their own group, covering `Registration`'s member and event and `Event`'s manager and address, citing the ADR
- ::S3:: Point the README's multi-tenancy line at the ADR, so the one existing record of the decision leads to the full one
- ::S4:: Run the gates below

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-06_GHI-620_record-the-tenant-model.md`
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-06_GHI-620_record-the-tenant-model.md docs/adr/2026-12-06_tenant-model_0010.md README.md`, once S1 has written the ADR
- ::V3:: `bin/ci`, the repository's one local gate
- ::V4:: `gh pr checks` green on `lint`, `scan_js`, `scan_ruby` and `test`

None of these gates can read whether the ADR states the model and its alternatives faithfully, or whether the follow-up issue matches it. That is the owner's judgement on the diff and on the issue. S2 produces no diff, because an issue body is not a file.

## Open questions

- ::Q1:: `GroupScoped` loads the group with a bare `Group.find`, which the house style flags, and the policy pre-check is what refuses a non-member. Should the ADR (1) record that as accepted, since the policy is the boundary by design, or (2) open a second follow-up to scope the lookup through `Current.user`? Recommendation: 1.
- ::Q2:: Which milestone does S2's follow-up issue take: (1) `v1.x_cleanup`, beside #620, or (2) `v1.x`? Recommendation: 1.

## Settled

None yet.
