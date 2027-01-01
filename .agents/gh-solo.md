# GitHub conventions for this repository

Per-repo facts for the `gh-solo` skills that read this file. Its prose sets this repository's conventions, the places it differs from the skills' defaults, and wins on any conflict about them. Only the settings block below sets keys: the skills read nothing else here as a value, and a key the block leaves out takes the plugin's default. Anything not listed here follows the skills' own standards.

## Settings

```json
{
  "commit_types": ["build", "docs", "feat", "fix", "refactor", "test"],
  "mandatory_axis": {
    "name": "layer",
    "labels": {
      "backend": "An API, a service, a background job, a schema or a migration",
      "frontend": "A view, a component, a route, styling",
      "fullstack": "One thing that cannot be accepted from either side alone",
      "infra": "A pipeline, a deployment, a container, tooling or repository config",
      "docs": "Prose that is the point in itself: a README, a guide, an ADR"
    }
  },
  "reviewer_model": "opus"
}
```

## Worktrees

One worktree per issue, created with its branch, at `.claude/worktrees/GHI-{number}/`. That path is the only location Claude Code treats as managed, so entering it never prompts, where a worktree anywhere else prompts on every session. Create it immediately after `gh issue develop`, which is where the branch comes from:

```bash
git worktree add .claude/worktrees/GHI-{number} {branch}
```

The repository root holds the default branch and stays on it. An issue is worked in its own worktree unless the owner says otherwise for that issue. A permanently checked-out trunk is also what the `pr-flow` skill's merge step assumes when it declines `--delete-branch`.

A stack is the exception, and takes one worktree for the whole stack. `gh stack sync` and `gh stack rebase` rewrite every branch in it, and git refuses to move a branch checked out in another worktree, so a worktree per branch fails a cascade rebase partway through and leaves the stack half-moved. The `pr-flow` skill's stack workflow states the same trap from its own side.

A new worktree carries no gitignored state, and needs none for `bin/ci`: its first step is `bin/setup`, and it seeds and resets the test database itself. Running the server there does need one step first, `bin/rails db:prepare`, or the first request answers `ActiveRecord::PendingMigrationError` rather than a page, which names the database and reads like a connection problem. `config/master.key` is worth copying in from an existing checkout even though development needs none of it, because `bin/rails credentials:edit` mints a fresh wrong one rather than failing and `Rails.application.credentials` returns nil instead of raising.

Remove the worktree before deleting the branch, `git worktree remove .claude/worktrees/GHI-{number}`. A branch still checked out somewhere cannot be deleted from the root.

## Commit and branch types

`commit_types` in the settings block sets them, against the skills' default five.

`build` is the one that differs in substance: it absorbs both `chore` and `ci`, and it accounts for roughly half the commits on `main`. Neither `chore` nor `ci` is a type here. The one `ci:` subject on `main`, 9b0bcc2, is a dependabot squash and was a mistake.

One vocabulary, three places: the branch name, the commit headers on the branch, and the pull request title.

## Milestones

Every issue except an epic carries a milestone, so `gh issue list --milestone` and the tracker's ordering find every issue the work lands on. `BACKLOG` is the milestone when no release fits yet.

An epic never carries one. It is a context container, grouping issues by what they are part of, while a milestone is a release, grouping them by when they ship, and an epic's children routinely ship in different releases. This overrides the tracker skill's advice to milestone the epic too.

Where a milestone's description has `## Track` sections, `.github/workflows/milestone-tracks.yml` keeps their boxes, so no agent edits a box by hand. It ticks an issue's line when the issue closes, unticks it when the issue reopens, and adds a closed issue with no line, ticked, under `## Done outside the tracks`. Placing a new issue into a track and renumbering the list stay manual.

## CI check-run names

`main` requires exactly these: `lint`, `scan_js`, `scan_ruby`, `test`. Requiring anything beyond them is a decision rather than a default.

They are job ids from `.github/workflows/ci.yml`, because no job there sets a job-level `name:`. `enforce_admins` is on, so adding or renaming a required job means moving `required_status_checks` in the same change or every open pull request waits forever on a check that never reports.

**Required is not the same as present, so read that list as what `main` demands rather than as an inventory of what appears.** `.github/dependabot.yml` is the one non-required check-run in use: GitHub validates that file and reports a check named after it, from the `dependabot` app, `app_id` 29110, rather than from the Actions app. It is reported against the head of a push whose commits change that file, not against every later head of the pull request, so it is normally absent by the time a branch is reviewed. Established by reading `gh api repos/{owner}/{repo}/commits/<sha>/check-runs` across a branch's successive pushed heads, which is also how to re-establish it: the check appears on the head that carried the change and on no head after it, and it is absent even from the commit that edited the file where that commit was not itself a pushed head. It gates nothing and belongs in no `required_status_checks` entry.

Every required check is pinned to `app_id` 15368, GitHub Actions, so only a run of the workflow can satisfy them. **State `app_id` when adding a check, never omit it:** omission means "whichever app reported this last", not "any app", and `-1` is the value for "any app".

**The browser suite has no check of its own, and adding one is a decision rather than an oversight to correct.** It runs from `bin/ci` on a developer machine and reports nowhere, so the pull request's `## Verification` box is its only gate and `.agents/testing.md` states that running it is required. The reasoning is in `docs/adr/2026-09-04_browser-verification_0005.md`.

They run in parallel and stay separate deliberately. Merging them into one job couples failures that have nothing to do with each other: a RuboCop nit would hide the security scans behind it, and a red scan would stop `actions/cache` saving the RuboCop cache, since its post step is guarded by `success()`. The decision record `docs/adr/2026-08-20_github-repository-conventions_0001.md` has the detail. Do not group them again.

The local gate is `bin/ci`, a superset of every required job that also replants the test seeds. It runs the specs, and then the browser suite, in four processes, as [`testing.md`](testing.md) describes, and another heavy job on the machine at the same time makes the browser suite slower and more likely to fail. Never invent a check command for this repository; it is that one.

## Screenshots per criterion

A pull request gets one comment of screenshots when any acceptance criterion of its issue changes what a screen shows, whatever the issue's labels, so every acceptance criterion can be judged on screen without checking out the branch. Each section is one screen state as it looked before the branch and after it, headed by the key of every acceptance criterion that state shows, as in `### AC1, AC3 - the dialog opens`: criteria one state shows share its section, a criterion that needs a state of its own gets one, and every key heads at least one section.

Each section is a Before/After table with a desktop row at 1280×800 and a phone row at 390×844, in the light theme. "Before" is `main`'s code on the same data, so the two columns differ only by the branch, and a state that did not exist before the branch says so in its Before cell instead of an image. Under every screenshot sits the page's route path with its parameters named, as in `/groups/:group_id/events/:id`, never a record id or a local URL.

A criterion nothing on screen can show, such as an absence or an email, gets a section with no image that names the spec example proving it. Screens the branch changed outside any criterion go in a closing "Also changed" section.

The comment is posted only once the review round has finished, which at the end of an `auto` or `go` chain means after the whole chain, never during implementation or before the reviewer has run. A screen that a later fix changes is taken again, and a new comment carrying every section replaces the earlier one.

`bin/pr-screenshots <pr-number> <states-file>` takes the pictures and posts the comment, and a rerun replaces the earlier comment, saving its body under `tmp/pr-screenshots/<pr-number>/` first. Choosing the states stays the author's work. The script serves Before from the merge base and After from the pull request's head, each on its own copy of the checkout's `storage`, so a state may press a save without changing the development database. The copy holds the branch's schema, so the script refuses where `db/schema.rb` differs between the two. It drives an external screenshot tool, which `CAPTURE_PATH` names and without which it refuses: the tool is `scripts/capture.mjs` in the `browser-verification` skill.

The states file is YAML: an `intro` paragraph, then `sections` in the comment's order, each a `heading` and optional `text` drawn under it. A section with a `url` is a state to shoot, and also takes:

- `route`, the path printed under each picture, with its parameters named.
- `as`, the email of the user to sign in as, minted a sign-in link just before it is spent; signed out without it.
- `steps` and `wait`, the tool's own step list and a selector to wait for before the shot.
- `alt`, with `before` and `after` descriptions of what each picture shows.
- `before`, text standing in the Before cell for a state the merge base did not have.

A section without a `url` is prose only, for a spec-example section or "Also changed".

```yaml
intro: Seen as an owner, on the development data.
sections:
  - heading: AC1, AC3 - the dialog opens
    as: owner.one@example.com
    url: /groups/1/events/2
    route: /groups/:group_id/events/:id
    steps: [ { click: "#cancel" } ]
    wait: dialog[open]
    alt: { before: no dialog, after: the dialog }
  - heading: AC2 - members who may not cancel
    text: An absence, proven by `spec/requests/events_spec.rb`.
```

## Dependencies

[`dependencies.md`](dependencies.md) owns dependency work: the update order, the `BUNDLED WITH` trap, the gems held below their latest release, and everything about Dependabot including what its pull requests are for and why their labels are left alone.
