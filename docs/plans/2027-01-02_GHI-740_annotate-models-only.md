> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: annotate models only (#740)

Issue #740 holds the acceptance criteria. On `main` at `ac312ce`, `bin/rails db:migrate` with nothing to migrate changed 14 files under `spec/`, as the issue describes.

## Approach

Two settings in `.annotaterb.yml` stop the gem from writing to specs and factories: `:exclude_tests: true` and `:exclude_factories: true`. They do not remove what it has already written, so the same commit deletes the schema comment from the 10 factories and 2 model specs that carry one. A script outside the repository deletes only the comment block, from its `# ## Schema Information` line to the last `#` line directly under it, so no line of code changes.

No spec is added. The gem runs only in development, so nothing under `spec/` loads it, and the gates below run the real command instead.

## Steps

- ::S1:: `build:` in `.annotaterb.yml`, set `:exclude_tests:` and `:exclude_factories:` to `true`, and in the same commit delete the schema comment from every file under `spec/` that carries one.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2027-01-02_GHI-740_annotate-models-only.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2027-01-02_GHI-740_annotate-models-only.md` exits 0
- ::V3:: `! grep -rq 'Schema Information' spec` exits 0 (AC3), seen exiting 1 before S1
- ::V4:: `bin/rails db:migrate` followed by `git diff --exit-code` exits 0 on the committed branch (AC1), seen exiting 1 before S1 with 14 files under `spec/` changed
- ::V5:: With a throwaway migration that adds a `scratch` column to `groups`, `bin/rails db:migrate` followed by `grep -q scratch app/models/group.rb` exits 0 (AC2) and `git diff --exit-code -- spec` exits 0 (AC1); the `grep` seen exiting 1 with `:skip_on_db_migrate: true`. The migration is then rolled back and deleted, and `git diff --exit-code` exits 0
- ::V6:: A throwaway script under `bin/rails runner`, which exits 1 when the file of any model with a table has no `Schema Information` line, exits 0 (AC4), seen exiting 1 with the comment removed from one model
- ::V7:: `capped -p bin/ci` passes, on whichever group `capped status` names free

No gate keeps a schema comment pasted into a spec by hand from coming back.

## Open questions

None.

## Settled

None yet.
