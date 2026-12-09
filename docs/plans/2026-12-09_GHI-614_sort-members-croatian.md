> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: sort member names by the croatian alphabet (#614)

## Approach

A new concern, `app/models/member/alphabetical.rb` (new), gives `Member` a stored ICU sort key and the `alphabetically` scope, `order(:sort_key, :id)`. The key is `ICU::Collation::Collator.new("hr").collation_key(full_name)` (N1), held in a BLOB column `members.sort_key` beside `members.sort_key_icu_version`, the `ICU::Lib.version` it was made with (N3), with an index on `(sort_key, id)`. The locale sits in the concern as one constant, since the key belongs to the member's ordering rather than the profile's (N2).

The key is written wherever its input changes (AC3), and every write skips validations and `updated_at`:

- `Member`, `before_create`, which runs after `belongs_to :user` has saved a new user and its profile, so a member made for a fresh address is keyed from the name the list will show.
- `UserProfile`, after save when `first_name` or `last_name` changed, re-keying every member of that user in one `update_all`.
- `User`, after update when `email` changed, the same way, since the shown name falls back to the address; the profile form changes the email through nested attributes while the profile itself may not change.

Not on every `Member` save: status and role updates save members read through `group.members`, where a lazy profile read raises under strict loading.

The task `members:rekey` in `lib/tasks/members.rake` recomputes every member's key and writes only the rows whose key or recorded version differs, printing how many it re-keyed (AC4). `MembersController#index` orders with `alphabetically` in place of its Ruby `sort_by` (AC5), so every tab sorts in SQL.

The migration adds both columns nullable and backfills nothing: this repository's migrations backfill in SQL so a later model change cannot rewrite them, and an ICU key can only be made in Ruby. The task is the backfill, run in this branch's deploy, which also covers N5 since #536 has already landed.

`ffi-icu` joins the `Gemfile`, and the `Dockerfile`'s base stage installs `libicu76` beside `libjemalloc2 libvips sqlite3` (N4).

The roster's own sort in `app/models/event.rb` and the `full_name` TODO in `app/models/user_profile.rb` stay out of this diff.

## Steps

- ::S1:: Add `ffi-icu` with `mise exec -- bundle add ffi-icu`, and `libicu76` to the `Dockerfile`'s base-stage `apt-get install` line; confirm from the installed gem's source that `Collator#collation_key` returns a binary String, what `ICU::Lib.version` answers, and that its library search covers `/usr/lib/*-linux-gnu`; one `build:` commit
- ::S2:: Add the migration for `members.sort_key` (binary), `members.sort_key_icu_version` (string) and the `(sort_key, id)` index, re-annotate `Member` and its factory, and write `Member::Alphabetical` with the key, the `alphabetically` scope and the three writes above; specs in `spec/models/member_spec.rb` for AC1, AC2 and AC5 and for the create-time key, in `spec/models/user_profile_spec.rb` and `spec/models/user_spec.rb` for AC3; one `feat:` commit
- ::S3:: Order `MembersController#index` with `alphabetically`, dropping the `sort_by` and its comment; in `spec/requests/members_spec.rb` replace the case-only order example with AC1's Croatian names on the Active tab, and prove the Paused, Invited and Inactive tabs follow the same order; one `feat:` commit
- ::S4:: Add `members:rekey` to `lib/tasks/members.rake` and its spec `spec/tasks/members_rekey_spec.rb` (new), for AC4; one `feat:` commit

Every example that proves a criterion carries a `GHI-614 AC{n}` comment on one line, one per criterion it proves. Order is asserted on names written by hand, never on key bytes, which differ between ICU 76 and 78.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-09_GHI-614_sort-members-croatian.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-09_GHI-614_sort-members-croatian.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/models/member_spec.rb spec/models/user_profile_spec.rb spec/models/user_spec.rb` passes, the AC1 and AC2 examples watched failing on the key computed from `full_name.b` (byte order) and AC1 again on the locale `"en"`, which puts Ljubić before Lukić; the AC2 nameless example on a key from the profile's own two names alone; the AC3 examples with each write removed in turn; the AC5 walk on `order(:sort_key, id: :desc)`
- ::V4:: `mise exec -- bin/rspec spec/requests/members_spec.rb` passes, the AC1 example watched failing against the pre-fix `sort_by`, and each other tab's example on that tab left unordered
- ::V5:: `mise exec -- bin/rspec spec/tasks/members_rekey_spec.rb` passes, watched failing on a task that writes every row whether or not it differs
- ::V6:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see the production image finding `libicu76` (N4), nor whether the CI runner's ICU loads, which only the `test` check on the first push carrying `ffi-icu` shows. Until the owner runs `bin/rails members:rekey` in this branch's deploy, every existing member has no key and the members tabs list them in id order. Whether the order reads right on real names stays the owner's call.

## Open questions

None.

## Settled

- ::Q1:: Should the server re-key on boot rather than leave `members:rekey` to a manual run after a deploy, an ICU upgrade or a copied database? Yes, settled by the owner in the session on 2026-12-09 and folded into #614 as AC6: `bin/docker-entrypoint` runs `members:rekey` after `db:prepare`, proven by `spec/lib/docker_entrypoint_spec.rb` (new).
- ::Q2:: Should the screenshots rule in `.agents/gh-solo.md` follow visible acceptance criteria rather than the issue's labels, and land in this pull request? Yes to both, settled by the owner in the session on 2026-12-09, after this `backend` issue's AC1 reached the merge door with no screenshots.
