> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: fix ADR 0007's test-environment claim (#702)

Issue #702 holds the acceptance criterion. The sentence is the last paragraph of *Alternatives considered* in `docs/adr/2026-10-08_strict-loading_0007.md`.

## What the code shows

posse_party sets `strict_loading_by_default = true` and `strict_loading_mode = :n_plus_one_only` in its `config/application.rb`, and none of its environment files overrides either, so its test environment runs strict. The other surveyed applications that configure strict loading at all set only `action_on_strict_loading_violation`, which enables nothing, so posse_party is the one exception and the rest of the sentence stands.

## Approach

The sentence is corrected in place, since it is a factual claim about the survey and the ADR should not go on stating it. The correction is recorded the way #610 recorded its amendment: the `## Status` line names #702 beside #610, and `## Amendments` gains a dated #702 entry saying what the sentence claimed and what the code shows.

## Steps

- ::S1:: `docs:` in `docs/adr/2026-10-08_strict-loading_0007.md`, the survey sentence names posse_party as making `:n_plus_one_only` its default in `config/application.rb`, so it runs strict in every environment, test included, and keeps "none enforces the per-query call"; the `## Status` line adds "and 2026-12-19 by #702"; `## Amendments` gains a 2026-12-19 #702 entry.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-19_GHI-702_adr-0007-test-env-claim.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-19_GHI-702_adr-0007-test-env-claim.md docs/adr/2026-10-08_strict-loading_0007.md` exits 0

No code changes, so no spec, linter or `bin/ci` run is owed. The gates cannot see whether the corrected sentence matches posse_party's code; that was read from the example clone and is the review's to check.

## Open questions

None.

## Settled

None yet.
