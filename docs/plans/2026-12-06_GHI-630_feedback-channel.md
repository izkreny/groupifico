> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Record the feedback channel

Issue #630, a spike. Its deliverable is an ADR recording why in-app feedback is a home-grown form whose submissions are filed as issues in a private GitHub repository, as #405 decided and #406 built.

## What the record is written from

- The code as it stands: `Feedback`, `Feedback::Filing`, `Feedback::GithubIssue`, `Feedback::FileIssueJob`, the `prune_feedback` task in `config/recurring.yml`, and the `file_feedback` switch in `config/application.rb`
- #405's body and its plan, `docs/plans/2026-11-05_GHI-405_let-users-send-feedback.md`, for what was settled: the 66-day retention, the `[F<id>]` marker searched before a retry opens a second issue, the 11-attempt retry schedule, and the attachment upload a fine-grained token was accepted on
- The 2026-11-04 research summarised in #630's body, for the hosted tools and their prices, cited as dated there rather than re-priced
- #396's N2 and `docs/BACKUP.md`, for the screenshot backup decision already made, and #417, which moves attachments to R2
- New for this spike, at the owner's request: self-hosted support and feedback tools that could have received the feedback instead, starting from [Chatwoot](https://github.com/chatwoot/chatwoot), each checked in its own repository and docs for its stack, the services it needs beside SQLite, its stated memory floor, its licence, whether it is maintained, and whether an app can post into it server-side

## What the ADR records

- **The decision as built.** Capture is a home-grown form, because no web widget reliably captures a screenshot in a phone browser and a file input taking a screenshot the member already took is the one path that works. The destination is a private GitHub issue, opened by a background job, so feedback is triaged with `gh` and never reaches the public tracker.
- **Capture and destination are separate choices.** The phone constraint keeps the form whatever receives it, so self-hosted tools compete only as the destination, against a GitHub issue and the email the research suggested.
- **The alternatives weighed.** Hosted widgets, on cost and on phones. GlitchTip and Sentry self-hosted, on memory. Self-hosted inboxes, helpdesks and feedback boards, Chatwoot first, on the services they add beside SQLite on a small host, against what they offer that an issue does not, such as replying to the sender.
- **What the choice costs.** The GitHub dependency and the private repository's fine-grained token, the undocumented attachment endpoint, the retry window of about 7 hours, what happens to a feedback whose last attempt fails, and that feedback text and screenshots are personal data held by GitHub.
- **The screenshot backup.** Accepted as #396 decided it: once filed, the screenshots live in the issue and the app's copy is pruned after 66 days, so only feedback not yet filed holds its screenshots on the server alone; #417 changes where they are stored.
- **When to revisit.** The triggers that would reopen the decision, such as wanting to reply to the sender in the app, feedback volume outgrowing `gh` triage, or leaving GitHub.

## Steps

- ::S1:: Write `docs/adr/2026-12-06_feedback-channel_0011.md` (new) in the shape of the ADRs beside it, Accepted, carrying the sections above, citing upstream projects by their GitHub URLs
- ::S2:: Run the gates below

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-06_GHI-630_feedback-channel.md`
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-06_GHI-630_feedback-channel.md docs/adr/2026-12-06_feedback-channel_0011.md`, once S1 has written the ADR
- ::V3:: `bin/ci`, the repository's one local gate
- ::V4:: `gh pr checks` green on `lint`, `scan_js`, `scan_ruby` and `test`

None of these gates can read whether the ADR states the decision, its alternatives and its costs faithfully. That is the owner's judgement on the diff.

## Open questions

None.

## Settled

None yet.
