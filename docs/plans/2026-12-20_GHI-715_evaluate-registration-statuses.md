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

None. Each question the plan opened, and each the research and the inventory raised, is under `## Settled`.

## Settled

Each question the owner settled on #716, recorded here because the pull request body's `## Settled` is capped. Q1 to Q4 are the ones this plan opened.

- ::Q1:: Does asking a `maybe` again need the answer's own time, such as `answered_at`, so the question is due only while the ask is newer than the last answer, or does any asked `maybe` stay due until it becomes a yes or a no? No extra field: a member on the list whose answer is `unanswered` or `maybe` owes an answer until it is a yes or a no, the request having no part in it since Q6, because a yes or a no is the answer the app is after. `maybe` stays a value of its own, since somebody chose it, where `unanswered` means nobody has. When somebody asked, and how an answer moved, waits for notifications (#147) and the registration's history (#480), which will record both. Decided by the owner on 2026-12-20.
- ::Q2:: Is the column renamed from `status` to `answer`, now that it holds nothing else? Renamed to `answer`: the column holds nothing but the member's answer, and the name stops `registration.status` being read as `member.status`. The form parameter and the import file's key move with it. Decided by the owner on 2026-12-20.
- ::Q5:: How is the ask recorded once `reserved` and `response_requested` are gone? A nullable `response_requested_at` time: empty means not asked yet, and it carries the time the roster's Send again dialog and #382 show, which `updated_at` stops carrying once an answer can overwrite it. Decided by the owner on 2026-12-20.
- ::Q3:: What do the state machine and history #480 plans for `Registration` still have to do once the ask is a time rather than a status? A history without a state machine: any answer may follow any other, so there are no transitions to refuse, and the one rule, an event still open to answers, stays a validation. #480 is rewritten to keep a row per answer change with who made it and when. Decided by the owner on 2026-12-20.
- ::Q4:: Does ADR 0008 get a line pointing at ADR 0012 where it plans `Registration`'s shape, or does ADR 0012 stand alone? ADR 0008 is amended the way ADRs 0005, 0007 and 0008 already record later changes: its Status line names #715, and an entry under `## Amendments` says `Registration` takes the shape ADR 0012 records, a history without a state machine, while `Event` keeps the plan. Decided by the owner on 2026-12-20.
- ::Q6:: Which screens ask a member who is on the list but has not been asked? Every one of them: a registration means its member may answer, so every list, To do included, and the group home's hero card ask them. Sending the request email is a separate action, and it sets `response_requested_at`. Decided by the owner on 2026-12-20.
- ::Q7:: What happens to #642's request without email, now that everyone on the list sees the event on To do? Removed: a request always sends its email, and asking the group in its own chat needs nothing from the app, so the request sheets lose their switch and the copy-the-To-do-link alert. Decided by the owner on 2026-12-20.
- ::Q8:: Who can be sent the request email? Any active member on the list whose answer is `unanswered` or `maybe`, as often as needed: one request action that each time emails and sets `response_requested_at`, with Send again merged into it, and the bulk request reaching everyone who has not said yes or no. Decided by the owner on 2026-12-20.
- ::Q9:: What does the answer mean once an event has ended? Whether they went, in the same column, with only yes or no offered, as #159 shipped it; no separate attendance record. Until #480's history lands, an answer corrected after the event overwrites what was said before it. Decided by the owner on 2026-12-20.
- ::Q10:: Which integer does each answer store? `{ unanswered: 0, yes: 2, maybe: 3, no: 4 }`, written out as `Member`'s status is: the migration rewrites only `response_requested` rows, to 0 with `response_requested_at` taken from their `updated_at`, and no yes, maybe or no row is touched. Decided by the owner on 2026-12-20.
- ::Q11:: Who may set an answer back to `unanswered`? Nobody: `unanswered` is only the starting value, and once an answer is chosen it moves between yes, maybe and no, a manager's correction (#530) included. Decided by the owner on 2026-12-20.
- ::Q12:: Which format does a group import file take after the rename? The new format only: an `answer` key with `unanswered`, `yes`, `maybe` or `no`, and an old file is converted before it is imported again. Decided by the owner on 2026-12-20.
- ::Q13:: Which icon does the tally's `unanswered` tag get, now that `question-mark-circle` is the unconfirmed event status? `question-mark-circle`, in the page's ink as `reserved` is today, and the unconfirmed event status moves to `exclamation-circle`, since an unconfirmed event is waiting on somebody to confirm it; compared on https://claude.ai/artifact/1agT5u3A5MhbgbwDA1hbPg. Decided by the owner on 2026-12-20.
- ::Q14:: Which icons does an event's roster draw once the status holds only the answer? Only the yes, maybe and no icons, with no icon for `unanswered`, plus the paper plane wherever a request can be sent. Decided by the owner on 2026-12-20.
- ::Q15:: How does the roster's paper plane look and behave, now that request and Send again are one action? Muted while `response_requested_at` is empty and tinted in info once a request has gone, and every press asks for confirmation first, the first request included, because each one sends an email; the tinted plane's dialog also says when the last one went. Confirming the first request is new: today's plain plane sends on one press. Decided by the owner on 2026-12-21.
- ::Q16:: What is the tally's merged tag called on screen? "unanswered", the value's own name, everywhere the tag or the value is labelled: "no reply" and "not answered yet" both suggest somebody asked, and `unanswered` claims nothing. The events filter's `not_answered` key follows. Decided by the owner on 2026-12-21.
- ::Q17:: What is the request time's column called? `answer_requested_at`, in place of Q5's `response_requested_at`: it names what is chased, beside the `answer` column Q2 settles, and the act of requesting it, where `asked_at` would read as being put on the list, which Q6 makes the ask, and `answer_asked_at` asks the answer rather than for it. The rest of the response-request vocabulary waits for #353's glossary. Decided by the owner on 2026-12-26.
