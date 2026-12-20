> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Evaluate registration statuses

Issue #715, a spike with a one-day time box. Its deliverable is an ADR recording the registration's new shape, replacing what ADR 0008 plans for `Registration`, and one follow-up issue per change it calls for. The owner's direction to test is in the issue's first comment, items 1 to 5; items 6 to 8 are the open questions below, and items 9 and 10 are the research in S1.

## How the decisions get made

The owner settles every decision, one question per turn, each with numbered options and a recommendation, and each answer lands numbered on the pull request before the ADR records it. The chain therefore stops for questions once the research is in, rather than running unattended to the review. Research is asked how apps and standards model an answer and an ask, never asked to confirm the split the comment proposes.

## Steps

- ::S1:: Run the research as parallel subagents, each citing its sources: a deep Mobbin search across calendar, event and team apps for how a guest's answer and an organiser's ask are recorded, whether "no answer yet" is a state of its own, and how a maybe is chased; and deep web research on the established models, reading RFC 5545's `PARTSTAT` and `RSVP` parameters from the RFC itself, the calendar APIs that implement them, and how design systems draw an invitation's answer
- ::S2:: Inventory every reader and writer of `registrations.status`: `app`, `spec`, `db/seeds*`, the mailers, `docs` and the README's ERD, and the registration entries `Group::Import` reads, since production holds imported rows
- ::S3:: Put each decision to the owner, starting with the questions below and any the research and the inventory raise, and record each answer on the pull request
- ::S4:: Write `docs/adr/2026-12-20_registration-statuses_0012.md` (new) in the shape of the ADRs beside it: the decisions, the research it rests on, and the explicit integer remap, because the enum is positional and dropping `reserved` renumbers every stored value
- ::S5:: Propose the follow-up issues, and the edits to the issues the ADR touches such as #480, #382 and #144, through the tracker's confirm table, and make them once the owner confirms
- ::S6:: Run the gates below

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-20_GHI-715_evaluate-registration-statuses.md`
- ::V2:: The `gh-solo` documentation check over the plan and the ADR, for backticked paths that do not resolve and code fences that do not close
- ::V3:: `bin/ci`, the repository's one local gate
- ::V4:: `gh pr checks` green on `lint`, `scan_js`, `scan_ruby` and `test`

None of these gates can read: whether the ADR states the owner's decisions faithfully, and whether the follow-up issues match it, is the owner's judgement on the diff and on the issues. The branch changes no code, so no test proves anything here.

## Open questions

- ::Q1:: Does asking a `maybe` again need the answer's own time, such as `answered_at`, so the question is due only while the ask is newer than the last answer, or does any asked `maybe` stay due until it becomes a yes or a no?
- ::Q2:: Is the column renamed from `status` to `answer`, now that it holds nothing else?
- ::Q3:: What do the state machine and history #480 plans for `Registration` still have to do once the ask is a time rather than a status?
- ::Q4:: Does ADR 0008 get a line pointing at ADR 0012 where it plans `Registration`'s shape, or does ADR 0012 stand alone?
