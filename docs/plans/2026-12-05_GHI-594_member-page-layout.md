> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: rework the member page layout (#594)

## Approach

### Tabs: a URL per tab, drawn by the lists' own tab row (N2)

The member page takes the lists' tabs as they are: links marked `aria-current`, each loading `group_member_path(group, member, tab: …)`, labelled "Manages (2)" and named "Manages (2 events)" and "Status history (3 changes)". That is what AC7 asks for word for word, it needs no new Stimulus controller, and the scroll arrows come along for free once the follow-up issue adds Created as a third tab. The canvas draws `role="tablist"` buttons, but a frame binds no structure, and the shipped lists are what the page copies.

`app/views/shared/_filter_tabs.html.erb` cannot be rendered as it stands, because it asks a `ListFilter` for its noun, its tabs and `polymorphic_path`. So the row moves into `app/views/shared/_tabs.html.erb` (new), whose locals are the nav's accessible label and the tabs, each with its name, count, noun, path and whether it is open, and `_filter_tabs` maps its filter onto those locals and renders it. This is a behaviour-preserving refactor in a commit of its own, ahead of any behaviour change, and the lists' existing request and system specs are its proof.

A `member_tabs` helper in `app/helpers/members_helper.rb` builds the tabs the page draws, in the order Manages, then Status history. Manages is drawn only while `@managed_events` holds any, and Status history only while `@status_changes` is loaded, so `MembersController#show` keeps its visibility rules unchanged (N7). The open tab is `params[:tab]` when it names a drawn tab, and otherwise the first drawn tab, so a missing, unknown or hidden tab never answers 404. With no tab to draw, the page draws no tab row and no panel. Only the open tab's panel is rendered, which is AC9.

The status change pages send the member back to the panel they came from. Their `redirect_to` in `Members::StatusChangesController` and the back and Cancel links on `app/views/members/status_changes/new.html.erb` and `app/views/members/status_changes/edit.html.erb` carry `tab: "status_history"`. Without that, a members administrator saving a change for a member who manages events would land on Manages and lose sight of the change they made.

### Status badge colour, from one place (N5)

A `member_status_badge(status)` helper in `app/helpers/members_helper.rb` draws the badge from a literal class per status: `badge-soft badge-info` for invited, `badge-soft badge-success` for active, `badge-soft badge-warning` for paused, and `badge-ghost` for inactive. Literal strings rather than an interpolated `badge-#{…}`, so Tailwind compiles each one. The header and the history table both call it. `app/views/events/_list_name.html.erb` also draws a ghost status badge, on the roster; it is outside AC2 and AC3, so it stays as it is and is named to the owner at the handoff.

### Header

The avatar grows from `w-16` to the canvas's 88px, `w-22`, and the header row centres it against its three rows: the name with its Edit pencil, then "Joined 14 Mar 2024" behind the `when` fact icon, then the badges. The status badge comes first and the role badges after it (`members/_roles` unchanged).

### Contact rows

The card keeps its `dl`, and each `dt` turns `sr-only`, so a screen reader still hears "Email" and "Mobile" before each value (AC6). Each `dd` is one row: the fact icon (`email`, `call`) as `size-icon-inline text-icon-muted` with `gap-icon-text` per N3, the value as a plain `link` (N4), and the copy button pushed to the row's right edge. The email is `trimmed @member.email, :a, href: "mailto:…"`, and the mobile is `phone_to`. The separate Email and Call icon buttons go, since the values are now those links. `clipboard_icon_button` and `clipboard_status` stay unchanged: the page is the helper's only caller, and its `ms-text-control` start margin becomes the least room between a trimmed email and its button.

Two earlier criteria get a stated fate:

- **#370 AC5's three-quarters cap on the email goes.** It existed to leave room for the copy and Email buttons, and only the copy button is left, so the email now trims at its button. Its system example becomes "trims a long email before its copy button".
- **#368's long-mobile wrap stays.** The mobile link wraps under the page's `wrap-anywhere`, and its examples keep checking that the copy button stays inside the card.

### Panels

The Manages panel is today's list without its `h3`, since the tab names it. The status history partial drops its heading row in the same way. Add status change moves to the top of the panel as a ghost button carrying the plus icon and its words, which is the canvas's shape and AC10. The panel stays a `section`, named by `aria-label`, because the styleguide renders the partial outside any tab, once per theme.

### Timeline dots and line (N6)

The phone timeline stays daisyUI's `timeline-snap-icon`. Its first row track and the dot's offset are set so that each dot's centre falls on the centre of its status's first line box (AC11). The `hr` above and below each dot stops 2px short of it (AC12). Both are asserted as measured geometry from `getBoundingClientRect` in `spec/system/member_detail_spec.rb`, rather than as classes.

### Specs that change or go

- **Request specs that change in `spec/requests/members_spec.rb`:** the `dd` list (Joined leaves the `dl`), the badge order, `dd span + button` (the value becomes a link), `#status_history a[aria-label='Add status change']`, and `[aria-labelledby=manages]`.
- **Request specs that change in `spec/requests/members/status_changes_spec.rb`:** the redirects, which carry `tab=status_history`.
- **System examples that go from `spec/system/member_detail_spec.rb`:** the 20px/16px icon example, the "12px after its value" example, and the `gap_to_row_end` lines for the Email and Call buttons, because those buttons no longer exist. Nothing asserts their absence.

Every new example names its criterion as `GHI-594 AC{n}` in its `WHY:` comment, which is what the criteria gate searches for. AC14 and AC15 are `READ`.

Out of scope: the Created tab (the follow-up issue), where the role badges finally live (#547), hiding contact rows from newcomers (#507), and whole-row Manages links (#576).

## Steps

- ::S1:: Extract the tab row from `app/views/shared/_filter_tabs.html.erb` into `app/views/shared/_tabs.html.erb` (new), with `_filter_tabs` rendering it, as a refactor commit with no spec change
- ::S2:: Add `member_status_badge` and draw the header's and the history table's status badges with it, the status before the roles, with request examples for AC2 and AC3 and a paint example in both themes
- ::S3:: Rework the header: the 88px avatar centred on the name row, the Joined row with its `when` icon, and the badges row, with a request example for AC1
- ::S4:: Rework the contact rows into icon, link and copy button with `sr-only` labels, drop the Email and Call buttons and their system examples, and replace the three-quarters example, with request examples for AC4, AC5 and AC6 and system examples for AC4's right edge on a phone and a desktop
- ::S5:: Add `member_tabs`, draw the tabs and the open panel alone, move Add status change to the top of the history panel, and send the status change pages back to `tab=status_history`, with request examples for AC7 to AC10 and a system example that picks a tab
- ::S6:: Centre the timeline's dots on their status lines and stop the line 2px short of each dot, with measured system examples for AC11 and AC12
- ::S7:: Add or extend the accessibility examples so axe runs over the member page with its tab row in organic and organic-dark, on a phone and on a desktop, for AC13

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-05_GHI-594_member-page-layout.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-05_GHI-594_member-page-layout.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/requests/members_spec.rb spec/requests/members/status_changes_spec.rb spec/requests/events_spec.rb` passes; each new AC1 to AC4 and AC7 to AC10 example was watched failing on the code before its step, and the AC5 and AC6 examples, which pass on `main`, were watched failing on a mutation: dropping the `if @member.mobile_phone` guard for AC5, and deleting the `dt` elements for AC6
- ::V4:: `mise exec -- bin/rspec spec/system/member_detail_spec.rb spec/system/members_list_spec.rb spec/system/events_list_spec.rb` passes after `bin/rails tailwindcss:build`; the AC2, AC4, AC9, AC11 and AC12 examples were watched failing on the code before their step, and the AC13 examples, which may pass on `main`, were watched failing on a mutation that strips the copy buttons' `aria-label`
- ::V5:: `mise exec -- bin/rspec spec/styleguide` passes, since `bin/ci` never runs it and the styleguide renders `members/_status_history` once per theme
- ::V6:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether the page reads like the canvas's phone and desktop artboards (AC14). That is the owner's look on the PR's screenshots, and the page is walked headless in both themes before the handoff.

## Open questions

None.

## Settled

None yet.
