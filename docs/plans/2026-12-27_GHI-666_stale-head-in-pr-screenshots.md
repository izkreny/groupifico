> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: fix the stale head in pr-screenshots (#666)

Issue #666 holds the acceptance criteria. The work is in `lib/pr_screenshots.rb` and `spec/lib/pr_screenshots_spec.rb`.

## What the code shows

`PrScreenshots::Run#shas` asks `gh pr view` for `headRefOid` and `baseRefName`, then fetches the base branch and `refs/pull/<n>/head` in one `git fetch`. The fetch brings the pushed commit in, but the method goes on using `headRefOid`, so an answer that is still the previous head decides what After serves.

N1 says to read `git rev-parse FETCH_HEAD` instead. With the fetch as it stands that returns the wrong commit: after a fetch of several refs, `FETCH_HEAD` resolves to the first one named, which here is the base. A throwaway pair of repositories showed it.

`PrScreenshots.earlier` recognises the script's own comments by `start_with?(HEADER)`, so nothing may be added inside `HEADER`, or a rerun would stop replacing the comments already posted.

## Approach

- **The head gets a fetch of its own**, `git fetch origin refs/pull/<n>/head` followed by `git rev-parse FETCH_HEAD`, and the base is fetched separately before it. This follows N1 except for the single fetch it assumes. `gh pr view` is still asked for `baseRefName`, per N2, and no longer for `headRefOid`.
- **The comment names the head in a line of its own between `HEADER` and the intro**, `After is served from <sha>.` The sha is written in full and without backticks, which GitHub shortens and links to the commit. `Comment#body` takes the head as a required argument, so no caller can leave it out.

## Specs

The AC1 example calls `Run#call` against real git: a bare repository as `origin`, holding `main` and a `refs/pull/1/head` two commits ahead of it, and a clone as the checkout. Only `gh` is replaced, by a script on `PATH` that answers with the older of the two commits as `headRefOid`. `db/schema.rb` differs in every commit, so `call` stops at its schema refusal, whose message names both commits it is about to serve. No server or browser starts.

The AC2 example reads the line from `Comment#body`. The existing example that pins the order of the comment's opening gains the new line.

## Steps

- ::S1:: `fix:` `Run#shas` fetches the pull request's head by itself and reads it from `FETCH_HEAD`, with the AC1 example
- ::S2:: `fix:` the comment names the head After was served from, with the AC2 example and the updated opening example

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-27_GHI-666_stale-head-in-pr-screenshots.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-27_GHI-666_stale-head-in-pr-screenshots.md` exits 0
- ::V3:: `bin/rspec spec/lib/pr_screenshots_spec.rb` passes, its AC1 example watched failing on the `headRefOid` code and again on the mutation that reads `FETCH_HEAD` after the one fetch of both refs
- ::V4:: `bin/rspec spec/lib/pr_screenshots_spec.rb` passes, its AC2 example and the opening example watched failing on a `Comment#body` that leaves the line out
- ::V5:: Straight after the implementation push, `Run#shas` run against this pull request returns the pushed commit, from a script that exits 1 when it does not
- ::V6:: `capped -p bin/ci` passes, on whichever group `capped status` names free

No local spec can show whether GitHub itself updates `refs/pull/<n>/head` late after a push. V5 is one sample of that and not a proof. If it ever returns an older commit, the branch's own ref is the one to read, since the push writes that ref directly.

## Open questions

- ::Q1:: A state whose `steps` press a save writes to the real development database, as the comment on #666 records. No acceptance criterion covers it. Where should it be solved? 1. In an issue of its own (recommended, and what this plan assumes). 2. Here, by a rule in `.agents/gh-solo.md` that states never save. 3. Here, by giving each run a throwaway copy of the database.

## Settled

None yet.
