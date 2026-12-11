> 🤖 Written by AI --- read/modified by izkreny! 🤓

# 0011. Feedback as private GitHub issues

## Status

Accepted, 2026-12-06.

Records the feedback channel #405 decided and #406 built, which until now lived only in that issue and its plan, `docs/plans/2026-11-05_GHI-405_let-users-send-feedback.md`. #630 asked for the reasons, the tools weighed, and what the choice costs. The hosted tools come from research done for #405 on 2026-11-04 and summarised in #630. The self-hosted support tools were checked for #630 on 2026-12-06, at the owner's request, in each project's own repository and docs.

## Context

The members are mostly on phones, and what goes wrong for them is mostly something on a screen. A report is worth most with a screenshot, so the screenshot shaped the decision more than anything else.

Two choices hide inside "a feedback channel", and they are made on different grounds:

- **Capture** is how a member hands over a report from inside the app.
- **Destination** is where the report lands and is triaged.

Three facts settle capture before any destination is weighed:

- **No web widget reliably captures a screenshot in a phone browser.** The Screen Capture API is unsupported on Android browsers, html2canvas output breaks on iOS, and Sentry hides its screenshot button on mobile.
- **A file input works everywhere.** The member takes a screenshot with the phone's own buttons and picks it from the gallery, which is why the form asks for the screenshot first.
- **Only a form the app owns guarantees that path**, along with the context captured without typing: the page, the device details and the deployed revision, as #405 lists them.

## Decision

### Capture is a home-grown form

A signed-in member opens Send feedback from the avatar menu. They may attach up to 3 screenshots, each a PNG, JPEG, GIF or WebP of at most 5 MB judged by its content, and they describe what happened. `Feedback` stores the description, the context and the screenshots, and the member sees a thank-you page whether or not GitHub is reachable.

### The destination is an issue in a private GitHub repository

`Feedback::Filing` enqueues `Feedback::FileIssueJob` once the row commits. The job opens one issue titled `[F<id>]`, carrying the description, the screenshots and the context list. `Feedback::GithubIssue` makes the calls over `Net::HTTP`, with a fine-grained token limited to that one repository, so the `gh` CLI is never needed at runtime and no gem is added.

The issue is private because feedback is personal data and this tracker is public. It is an issue rather than an email, the research's suggestion, because it is triaged with `gh` beside the code, can be labelled and linked, and stays searchable.

### A retry never opens a second issue

`file_issue` returns early once the row has an `issue_number`. Before opening an issue it looks for one already titled with the row's marker since the row was created, because an earlier attempt may have timed out after GitHub had opened it. The job tries 11 times in all, retrying network errors and GitHub's refusals with waits of about n⁴ seconds, roughly 7 hours from the first attempt to the last, so an outage of a few hours still ends in an issue.

### The issue keeps the report; the app forgets it

`Feedback.prune` runs daily from `config/recurring.yml` and destroys each filed row and its screenshots 66 days after it was saved. A row that never became an issue is never pruned, because it exists nowhere else.

## Alternatives considered

**A hosted feedback widget: Shake, Sentry, Ybug, Userback or Gleap.** Each would have been quicker to add. Each lost twice. Once a free tier stops fitting, those with phone-friendly features cost from about €276 to $1,920 a year, at 2026-11-04 prices, against a one-off build. And none captures a screenshot in a phone browser, which was the feature that made a widget attractive.

**Self-hosted error tools: GlitchTip or Sentry self-hosted.** No fee, but GlitchTip adds PostgreSQL beside SQLite, and Sentry self-hosted does not fit a small host. Both are error trackers first, and error monitoring is a separate decision, #345.

**A self-hosted inbox, helpdesk or feedback board.** These were not weighed for #405. Since the phone constraint keeps the form whatever receives the report, each competes only as the destination: the app would post into its API in place of GitHub's. Each also runs as a second service beside the app.

- **[Chatwoot](https://github.com/chatwoot/chatwoot)**, a Rails 8.0 omnichannel inbox, MIT apart from its enterprise directory. It is the strongest candidate: a member could be answered in a conversation, which an issue cannot do, and its Application API takes multipart attachments on a message. It needs PostgreSQL, Redis and a Sidekiq worker, and states 2 cores and 4 GB of RAM as its minimum. That is a second application with its own database, cache and worker to run and keep updated, for one channel.
- **[Zammad](https://github.com/zammad/zammad)**, a Rails 8.1 helpdesk under AGPL-3.0. Chatwoot is not the only Ruby option, but Zammad is heavier still: PostgreSQL 15+, Redis 7+, a strongly recommended Elasticsearch, and a minimum of 2 cores and 6 GB of RAM, plus 4 GB for Elasticsearch on the same host. Its embeddable form takes one attachment.
- **[Astuto](https://github.com/astuto/astuto)** and **[Helpy](https://github.com/helpyio/helpy)**, the other Rails projects in this space, are out. Astuto, a feedback board, is archived and says it is no longer maintained. Helpy, a helpdesk on Rails 4.2, last released in 2020. Both need PostgreSQL.
- **[Fider](https://github.com/getfider/fider)**, a Go feedback board under AGPL-3.0, has the closest API, `POST /api/v1/posts` with up to 3 images. But it is a public voting board, not a private inbox, and it needs PostgreSQL and an email provider to start.
- **[osTicket](https://github.com/osTicket/osTicket)** and **[FreeScout](https://github.com/freescout-help-desk/freescout)**, PHP helpdesks on MySQL, take a ticket with attachments over an API, FreeScout's only through its API & Webhooks module. **[Libredesk](https://github.com/abhinavxd/libredesk)**, a Go helpdesk, needs PostgreSQL and Redis. Each adds a second language runtime to operate.

None runs on SQLite, so each would add a database server beside an app that needs none, and Chatwoot, Zammad and Libredesk a Redis cache too.

## Consequences

**Feedback depends on GitHub and on one token.** A GitHub outage longer than the retry window, a revoked or expired token, or a change to GitHub's terms stops the filing. The private repository's name and the token sit in Rails credentials as `github.feedback_repository` and `github.feedback_token`.

**The screenshot upload is not in GitHub's REST reference.** `POST https://uploads.github.com/user-attachments/assets` is the endpoint `gh` uses, and it accepted the fine-grained token on 2026-11-05. GitHub may change it without notice. If it refuses, the screenshots can be committed to the private repository through the Contents API and embedded by path, as #405 planned. A classic token is never the fallback, since it would write to every repository, this public one included.

**A feedback whose last attempt fails waits silently.** After the 11th attempt the error reaches Solid Queue, which records the failed job, and nothing alerts anyone. A screenshot whose file is missing fails at once, since `blob.download`'s error is not in the retry list. The row keeps `issue_number` empty and is never pruned. It is filed again from `bin/kamal console -d production` by calling `file_issue` on it. How production failures reach the owner is #345's question.

**Feedback is personal data held by GitHub.** The description, the screenshots, the member's user id and their device details leave the app for a third party, under GitHub's terms. The app's own copy is gone 66 days after the feedback was saved, once it has become an issue.

**Screenshots are not backed up, and that is accepted.** #396 left Active Storage out of the backup on purpose, as `docs/BACKUP.md` says. A filed screenshot lives on in its issue, and the app's copy is pruned anyway. Only feedback not yet filed holds its screenshots on the server alone, within the retry window or after a failure. Losing the server then loses those screenshots, but not the description and context, which are in the backed-up database. #417 moves attachments to R2, which changes where they live but not this reasoning.

**Nobody can be answered in the app.** The thank-you page says not every message gets a reply. The app has nowhere to show one, so the email on the member's account is the only way back to them.

**The decision is revisited when any of these arrives:**

- wanting to answer members in the app, where Chatwoot is the first candidate to weigh again
- more feedback than `gh` triage handles comfortably
- leaving GitHub, or GitHub withdrawing the attachment upload
- a host with room for PostgreSQL and Redis beside the app
