> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: return the back chevron to the list as left (#676)

## Approach

**The origin is remembered per history entry, never per tab or per record.** A Stimulus controller, `app/javascript/controllers/list_return_controller.js` (new), sits on `<body>` in `app/views/layouts/application.html.erb`. The body is replaced on every visit and the controller with it, so what one page hands the next lives at the module's scope, which lasts as long as the document; `<html>` would outlive the visits, but a document that opens on the `entry` layout, such as sign-in, keeps that layout's `<html>` for its whole life. When a visit leaves a list page (the events or members index, marked as its `list` target), the controller records the list's URL as it stands at that moment, cursor, tab and filters included, the scroll position, and the record: the list's path and the next segment, so an edit opened from a row's pencil hands the list to the event its save redirects to. Each later advance or replace visit hands that origin on only while the new path stays inside the record's path, so the edit form and the show its save redirects to carry it (AC3), and anything outside drops it. A restore visit, Back or Forward, reads what its own entry held. Where a screen draws the chevron as its `back` target, the chevron points at the origin's list, or at the section's root it carries in `data-list-return-root` where there is no origin, because Turbo restores a snapshot by its URL and another opening's list would otherwise ride along; a press scrolls the list to the saved position on `turbo:load`, after Turbo's own scroll to the top.

**The entry is keyed by the Navigation API's `navigation.currentEntry.key`, kept in `sessionStorage`.** It names one history entry, survives a reload and is new on every push. Turbo's own keys do neither across documents: `History#start` mints a fresh `restorationIdentifier` on every full load, and `restorationIndex` counts again from 0 in each document, so a later visit in the tab could overwrite an earlier entry's list with another one (RF2). A full load whose navigation type is `navigate`, a shared link or a typed URL, clears its entry first, because Chromium keeps the entry and its key when that URL is the one already open, so a fresh visit keeps the chevron on the section's root (AC4).

**Browsers without the Navigation API keep the root.** Safari before 26.2 and Firefox before 147 lack it while `allow_browser versions: :modern` still admits them, and there the chevron leads to the section's root as it did before this change. The owner settled it: only modern browsers are welcome, and no fallback key that can name a wrong list (RF6, RF8).

**Scope is the two screens N1 names.** Only `events#show` and `members#show` opt in, through a `back_to_list:` local on `app/views/shared/_page_header.html.erb` that the layout passes on to `app/views/layouts/_header.html.erb`. Every `back:` override and every other pushed screen, such as New event, Invite by email or a place, keeps its link as it is. Nothing changes on the server: the list's URL already rebuilds every row "Load more" loaded (N2), and both lists stay exempt from Turbo's cache, so a restore visit still restores Turbo's own scroll (N5).

**Fizzy's referrer link, extended.** Fizzy stores the page left on every `turbo:before-visit` and points its back link there when the referrer's path is on an allow-list (N4), which fails AC3, since after a save the page left is the edit form, and AC4, since a single slot remembers an earlier opening of the same record. It keeps no scroll; OpenProject restores its meetings scroll by hand on `turbo:load`, the moment this controller uses.

## Steps

- ::S1:: Move `hold_scroll_on` from `spec/system/events_list_spec.rb` into `spec/support/scroll_helpers.rb` (new), taking the list's path instead of reading `/events`, so the members and edit specs can measure drift the same way; the existing GHI-608 scroll example calls it unchanged in behaviour; one `refactor:` commit
- ::S2:: `app/javascript/controllers/list_return_controller.js` (new) on `<body>` in `app/views/layouts/application.html.erb`, the `list` target on the events list in `app/views/events/index.html.erb`, the `back_to_list:` local on `app/views/shared/_page_header.html.erb` passed by `app/views/events/show.html.erb`, and the `back` target with its root and click action on the chevron in `app/views/layouts/_header.html.erb`; system examples in `spec/system/events_list_spec.rb` for AC1 (To do with a filter on and "Load more" pressed, the chevron returning to that URL with 20 rows at zero drift), in `spec/system/event_form_spec.rb` for AC3 (on a phone, "Load more" pressed, edit opened from the event and saved, and edit opened from a row's pencil and saved), and in `spec/system/event_detail_spec.rb` for AC4 (an event opened from the group's home in a later visit, Back to an opening from the home restored from a later opening's snapshot, and a fresh `visit`, each chevron on the events root) and for AC1 across a later visit in the tab (a member opened there, and the same event opened there from another list, each followed by Back and a reload); every press waits for the page to settle; one `feat:` commit, with the review's fixes in their own commits
- ::S3:: the `list` target on the members list in `app/views/members/index.html.erb` and `back_to_list: true` in `app/views/members/show.html.erb`; system examples in `spec/system/members_list_spec.rb` for AC2 (on a phone, Paused with a role filter on), in `spec/system/member_roles_page_spec.rb` for AC3 (roles edited and saved, then the chevron), and in `spec/system/member_detail_spec.rb` for AC4 (a fresh `visit` after an opening from the list); one `feat:` commit

Every example that proves a criterion carries a `GHI-676 AC{n}` comment on one line, one per criterion it proves. Rows are built with `create_list` and one named record, never a loop, within `FactoryBot/ExcessiveCreateList`'s cap of ten.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-12_GHI-676_back-chevron-returns-to-list.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-12_GHI-676_back-chevron-returns-to-list.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/system/events_list_spec.rb` passes after S1 with no example changed in outcome, and after S2 the AC1 example watched failing against the pre-fix chevron, which leads to the events root, and without the scroll restore
- ::V4:: `mise exec -- bin/rspec spec/system/event_form_spec.rb spec/system/event_detail_spec.rb` passes, the AC3 examples watched failing against the pre-fix chevron, without the scroll restore, and the pencil example with `record:` set to plain `path`; the AC4 home example with the origin kept in one slot per screen that arrivals never clear, the fresh-visit example with the `navigate` check removed, the snapshot example with the chevron's href set only when an origin exists, the later-visit member example with the entry keyed by `restorationIndex` alone, and the later-visit same-event example with it keyed by `restorationIndex` and the path
- ::V5:: `mise exec -- bin/rspec spec/system/members_list_spec.rb spec/system/member_roles_page_spec.rb spec/system/member_detail_spec.rb` passes, the AC2 and AC3 examples watched failing with `back_to_list: true` dropped from `app/views/members/show.html.erb`, AC2 also without the scroll restore, and the AC4 example watched failing with the `navigate` check removed
- ::V6:: `mise exec -- bin/rspec spec/styleguide` passes, since `bin/ci` never runs it and the styleguide draws the header and the page header
- ::V7:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see how the return feels on a phone, where the list redraws before it scrolls: that is the owner's look on the screenshots.

## Open questions

None.

## Settled

- ::Q1:: What happens on a browser without the Navigation API (Safari before 26.2, Firefox before 147), which `allow_browser versions: :modern` still admits? Its chevron keeps leading to the section's root, as before this change; only modern browsers are welcome, so no fallback key that can name a wrong list (RF6, RF8).
