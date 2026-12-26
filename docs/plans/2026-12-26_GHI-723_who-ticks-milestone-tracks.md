> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: say who ticks the milestone tracks (#723)

Issue #723 holds the acceptance criteria. The text goes in the `## Milestones` section of `.agents/gh-solo.md`.

## What the code shows

`.github/workflows/milestone-tracks.yml` runs `bin/milestone-tracks` when an issue closes or reopens. `lib/milestone_tracks.rb` then brings every numbered line of that issue's milestone in line with its issue, and adds each closed issue that has no line, ticked, under `## Done outside the tracks`. It leaves a description with no `## Track` heading untouched, and it never moves or renumbers a line, so placing a new issue stays manual.

## Approach

One paragraph closes the section, after the two about which issues carry a milestone. It names the workflow and what it does on a close and on a reopen, then says that no agent edits those boxes by hand. A last sentence keeps placing and renumbering manual, so the rule is not read as covering the whole list.

## Steps

- ::S1:: `docs:` in `.agents/gh-solo.md`, a paragraph at the end of `## Milestones` says that the workflow ticks, unticks and adds lines, that no agent edits the boxes by hand, and that placing a new issue into a track and renumbering stay manual.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-26_GHI-723_who-ticks-milestone-tracks.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans --ignore 'scripts/capture.mjs' docs/plans/2026-12-26_GHI-723_who-ticks-milestone-tracks.md .agents/gh-solo.md` exits 0
- ::V3:: `capped -p bin/ci` passes (AC2), on whichever group `capped status` names free

V2 ignores `scripts/capture.mjs`, which `.agents/gh-solo.md` already names as part of a skill outside this repository. No gate can see whether the paragraph describes the action correctly. That was read from the workflow and `lib/milestone_tracks.rb`, and is the review's to check.

## Open questions

None.

## Settled

None yet.
