> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: refuse a role another role implies (#358)

## Approach

`Member` gains a validation, `holds_no_implied_role`, that asks `Role#implies?` of every pair among the roles it holds, ignoring a row marked for destruction, and adds one error on `roles` per implied role, naming it and the role that already includes it: "Roles include Administrator, which is already part of the Owner role", the wording the roles form's locked switch already uses. It runs on every save, so a factory, a seed, an import and the roles form all meet it.

`Members::RolesController#update` needs no rescue of its own. `update!` assigns the roles and saves inside one transaction, so the `RecordInvalid` the validation raises rolls the replaced rows back, and Rails' default `rescue_responses` already answers `RecordInvalid` with `422` and `public/422.html`. A scratch run with the validation and no controller change answered a posted pair with `422`. This diverges from N1, which expected a rescue beside `Role::UnknownName`. That rescue exists because `UnknownName` is ours and Rails maps it to nothing, so the `update` WHY comment, which names one refusal, is rewritten to name both.

The scratch run also found every spec that builds an implied pair. Each moves to a pair no role implies while keeping what it proves. The widest such set is `events_administrator` with `members_administrator`, so the two Roles-tab layout examples in `spec/system/member_detail_spec.rb` draw two rows instead of three. Their `lines` literals change to match, and they still prove a line between rows and none under the last. `spec/models/member_spec.rb`'s "answers every module for a member holding owner alongside a module role" goes, since its premise is the state this branch refuses.

Production was imported from one file on 2026-12-01, whose members hold `owner` or nothing. Every role written since came through the roles form, whose locked switches post no implied pair. So no data migration, per N1.

## Steps

- ::S1:: `test:` move every spec that builds an implied pair onto one no role implies, green on `main` before the validation exists: `spec/models/member/filter_spec.rb`, `spec/models/member_spec.rb`'s `#role_names`, `spec/models/group/import_spec.rb`, `spec/requests/members_spec.rb`'s role tags, `spec/helpers/styleguides_helper_spec.rb`, `spec/requests/members/roles_spec.rb`'s grant-and-revoke and invited-owner examples, `spec/system/member_detail_spec.rb`'s two Roles-tab layouts and `spec/system/member_roles_page_spec.rb`'s revoke-everything example
- ::S2:: `feat:` `Member#holds_no_implied_role`, with model examples in `spec/models/member_spec.rb` for an owner holding administrator and an administrator holding a module role, each invalid with the error naming the implied role, and a member holding two module roles valid (AC1); the owner-alongside-a-module-role `#can_manage?` example goes
- ::S3:: `feat:` a request example in `spec/requests/members/roles_spec.rb` for an owner posting `owner` with `administrator`, answered `422` with the member's roles unchanged, and the `Members::RolesController#update` WHY comment naming both refusals (AC2)
- ::S4:: run `bin/ci` (AC3)

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-12_GHI-358_refuse-implied-roles.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-12_GHI-358_refuse-implied-roles.md` exits 0
- ::V3:: `bin/rspec spec/models/member/filter_spec.rb spec/models/member_spec.rb spec/models/group/import_spec.rb spec/requests/members_spec.rb spec/helpers/styleguides_helper_spec.rb spec/requests/members/roles_spec.rb` passes on S1 without the validation
- ::V4:: `bin/rspec spec/models/member_spec.rb` passes; the two invalid-pair examples were watched failing with the `validate :holds_no_implied_role` line removed, and the valid two-module-roles example, which passes pre-fix, was watched failing with the validation's `held.find` matching any other role
- ::V5:: `bin/rspec spec/requests/members/roles_spec.rb` passes; the posted-pair example was watched failing with the `validate :holds_no_implied_role` line removed, where the pair is stored and the response redirects
- ::V6:: `bin/rspec spec/system/member_detail_spec.rb spec/system/member_roles_page_spec.rb` passes
- ::V7:: `bin/ci` passes, browser suite included (AC3)

None of these gates see a role row written without `Member` saving, through `member.roles.create!`, `roles <<` or `Role.create!` on a saved member: AC1 asks `Member`, so that path stays open. Nor do they see a production row already holding a pair, which would fail that member's every later save; the Approach says why none is expected.

## Open questions

None.

## Settled

None yet.
