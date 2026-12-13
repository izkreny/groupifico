> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: tick milestone lines when an issue closes (#689)

## Approach

**What runs.** `.github/workflows/milestone-tracks.yml` (new) runs on `issues: types: [closed, reopened]` and calls `bin/milestone-tracks` (new) with the issue's milestone number. That script follows `bin/pr-screenshots`: a thin executable over `lib/milestone_tracks.rb` (new), plain Ruby with only the standard library, which `config.autoload_lib_once` already loads for the specs. RuboCop skips hidden directories, so the Ruby lives in `bin/` and `lib/` rather than under `.github/`, where nothing would lint it.

**What it does.** Each run reconciles the whole description rather than one line. It reads the milestone's description and every issue in that milestone with `gh api`, ticks the line of each closed issue, unticks the line of each open one, and appends each closed issue that has no line, ticked and numbered after the section's last item, under `## Done outside the tracks`. The heading is created at the end if it is missing. A run whose description has no `## Track` heading, or whose result equals what it read, writes nothing. A run triggered by an issue with no milestone exits 0 before any call (AC4). Lines are matched by `- [ ] N. #issue ` at the start of a line, so `#68` never matches `#686` and an `(after #N)` note is never read as an item. A line naming an issue no longer in the milestone is left as it is. Pull requests the milestone lists are skipped.

**Why the whole description.** A merge that closes several issues fires one run each. `concurrency` keyed on the milestone number with `queue: max` runs them one at a time and keeps every waiting run, where the default queue keeps only the newest pending run and cancels the one it replaces (GitHub's concurrency docs). Since each run reads every issue's state when it starts, the last run leaves every box right even if an earlier one was cancelled or never fired (AC5). The same reconcile also catches an issue closed by another workflow, whose `GITHUB_TOKEN` events start no run.

**Closed means closed.** An issue closed as not planned is ticked too, as the description's own rule says ("A closed issue is ticked").

**Line endings.** A description saved from the web form may carry `\r\n`. The script keeps each line's own ending, and appends new lines with the ending the description already uses.

**The job.** `actions/checkout@v7`, then `ruby/setup-ruby@v1` reading `.ruby-version` with no `bundler-cache`, since the script needs no gems, then `bin/milestone-tracks` (new) with `GH_TOKEN: ${{ github.token }}` and `permissions: issues: write`. It is not a required check, so `required_status_checks` does not change.

## Steps

- ::S1:: Write `lib/milestone_tracks.rb` (new): the reconcile over a description and a list of issues, and the `gh api` reads and the one write around it
- ::S2:: Write `bin/milestone-tracks` (new), which takes the milestone number and the repository from the environment, prints what it changed, and exits 0 when there is nothing to do
- ::S3:: Write `spec/lib/milestone_tracks_spec.rb` (new): one example per criterion on the reconcile (AC1 to AC4), one that runs `bin/milestone-tracks` (new) against a fake `gh` on `PATH` and asserts the write it sends and the run with no milestone that sends none (AC1, AC4), and one that loads `.github/workflows/milestone-tracks.yml` (new) and asserts the triggers and the per-milestone `queue: max` concurrency (AC5)
- ::S4:: Write `.github/workflows/milestone-tracks.yml` (new)
- ::S5:: Tick each of the issue's acceptance criteria as its proof lands

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-13_GHI-689_tick-milestone-lines.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-13_GHI-689_tick-milestone-lines.md` exits 0
- ::V3:: `bin/rspec spec/lib/milestone_tracks_spec.rb` exits 0, having been seen to fail on each of these mutations in turn: the tick always writes `[ ]` (AC1), a reopened issue keeps `[x]` (AC2), no line is appended under `## Done outside the tracks` (AC3), the write is sent even when nothing changed (AC4), and `queue: max` is removed from the workflow (AC5)
- ::V4:: `bin/rubocop lib/milestone_tracks.rb bin/milestone-tracks spec/lib/milestone_tracks_spec.rb` exits 0 and lists all three files as inspected
- ::V5:: `bin/ci` passes, browser suite included

No gate runs the workflow on GitHub, so the trigger, the token's permission and the queue are proved only by the spec reading the file. The first live run is this PR's own merge closing #689, which should tick #689's line in v1.x; the owner sees that on the milestone page. A merge closing several issues at once is not rehearsed.

## Open questions

None.

## Settled

None yet.
