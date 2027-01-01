> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: search for settled decisions before a UI change (#746)

Issue #746 holds the acceptance criteria. The text goes in the `### FRONT-END` section of `AGENTS.md`, which `CLAUDE.md` links to, so every agent session reads it.

## Approach

One bullet closes the section, after the one about JavaScript. It names the places a decision can sit, `docs/plans/`, `docs/adr/` and the comments on #366, then says who may change one and what to do where an acceptance criterion seems to contradict it. The owner approved the wording.

It stands in `AGENTS.md` itself rather than in a file under `.agents/`, because it has to be read before an agent knows that a decision exists.

## Steps

- ::S1:: `docs:` in `AGENTS.md`, a bullet at the end of `### FRONT-END` says where to search before changing any wording, control or layout a member already sees, and that a settled decision stands until the owner changes it.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2027-01-01_GHI-746_search-settled-decisions.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans --ignore '~/Projects/examples/rails/' docs/plans/2027-01-01_GHI-746_search-settled-decisions.md AGENTS.md` exits 0
- ::V3:: `sed -n '/^### FRONT-END/,/^### TESTING/p' AGENTS.md | grep -q 'A settled decision stands until the owner changes it'` exits 0 (AC1, AC2), seen exiting 1 before the edit
- ::V4:: `capped -p bin/ci` passes (AC3), on whichever group `capped status` names free

V2 ignores the reference-examples folder, which `AGENTS.md` already names and which sits outside this repository. No gate can see whether an agent follows the rule.

## Open questions

None.

## Settled

None yet.
