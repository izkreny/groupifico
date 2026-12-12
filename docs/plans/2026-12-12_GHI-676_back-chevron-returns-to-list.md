> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: return the back chevron to the list as left (#676)

## Approach

**The origin is remembered per history entry, never per tab or per record.** A Stimulus controller, `app/javascript/controllers/list_return_controller.js` (new), sits on `<html>`, which Turbo never replaces, so it sees every visit leave one page and land on the next. When a visit leaves a list page (the events or members index, marked as its `list` target) and lands on a screen whose chevron may return there (marked as its `back` target), it records the list's URL as it stands at that moment, cursor, tab and filters included, the scroll position, and the screen's path as the record. Each later advance or replace visit hands that origin on only while the new path stays inside the record's path, so the event's edit form and the show its save redirects to carry it (AC3), and anything outside drops it. A restore visit, Back or Forward, reads what its own entry held. When a page with an origin draws a `back` target, the chevron's href becomes the list's URL, and a press on it scrolls the list to the saved position once Turbo has rendered it.

**The entry is keyed by Turbo's `restorationIndex`, kept in `sessionStorage`.** Turbo's `restorationIdentifier` would be the natural key, but `History#start` replaces it with a fresh one on every full page load, reload included, while `history.state.turbo.restorationIndex` survives a reload and a pushed entry always owns its index, since pushing drops every entry after it. A full load whose navigation type is `navigate`, a shared link or a typed URL, clears its index first, so a fresh visit keeps the chevron on the section's root (AC4). A Back across a full-load boundary into an index a later document reused falls back to the root rather than a wrong list, which is no worse than the chevron today.

**Scope is the two screens N1 names.** Only `events#show` and `members#show` opt in, through a `back_to_list:` local on `app/views/shared/_page_header.html.erb` that the layout passes on to `app/views/layouts/_header.html.erb`. Every `back:` override and every other pushed screen, such as New event, Invite by email or a place, keeps its link as it is. Nothing changes on the server: the list's URL already rebuilds every row "Load more" loaded (N2), and both lists stay exempt from Turbo's cache, so a restore visit still restores Turbo's own scroll (N5).

**Fizzy's referrer link, extended.** Fizzy stores the page left on every `turbo:before-visit` and points its back link there when the referrer's path is on an allow-list (N4), which fails AC3, since after a save the page left is the edit form, and AC4, since a single slot remembers an earlier opening of the same record. It keeps no scroll. The scroll is put back by hand on `turbo:load`, which Turbo fires after its own scroll to the top, the same moment OpenProject restores its meetings scroll.

## Steps

- ::S1:: Move `hold_scroll_on` from `spec/system/events_list_spec.rb` into `spec/support/scroll_helpers.rb` (new), taking the list's path instead of reading `/events`, so the members and edit specs can measure drift the same way; the existing GHI-608 scroll example calls it unchanged in behaviour; one `refactor:` commit
- ::S2:: `app/javascript/controllers/list_return_controller.js` (new) on `<html>` in `app/views/layouts/application.html.erb`, the `list` target on the events list in `app/views/events/index.html.erb`, the `back_to_list:` local on `app/views/shared/_page_header.html.erb` passed by `app/views/events/show.html.erb`, and the `back` target with its click action on the chevron in `app/views/layouts/_header.html.erb`; system examples in `spec/system/events_list_spec.rb` for AC1 (a tab other than Upcoming, a filter on, "Load more" pressed, the chevron returning to that URL with 20 rows at zero drift), in `spec/system/event_form_spec.rb` for AC3 (edit, save, then the chevron), and in `spec/system/event_detail_spec.rb` for AC4 (an event opened from the group's home after the same event was opened from the list, and a fresh `visit` after an opening from the list, each chevron landing on the events root at the top); one `feat:` commit
- ::S3:: the `list` target on the members list in `app/views/members/index.html.erb` and `back_to_list: true` in `app/views/members/show.html.erb`; system examples in `spec/system/members_list_spec.rb` for AC2 (a tab other than Active and a filter on), in `spec/system/member_roles_page_spec.rb` for AC3 (roles edited and saved, then the chevron), and in `spec/system/member_detail_spec.rb` for AC4 (a fresh `visit` after an opening from the list); one `feat:` commit

Every example that proves a criterion carries a `GHI-676 AC{n}` comment on one line, one per criterion it proves.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-12_GHI-676_back-chevron-returns-to-list.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-12_GHI-676_back-chevron-returns-to-list.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/system/events_list_spec.rb` passes after S1 with no example changed in outcome, and after S2 the AC1 example watched failing against the pre-fix chevron, which leads to the events root
- ::V4:: `mise exec -- bin/rspec spec/system/event_form_spec.rb spec/system/event_detail_spec.rb` passes, the AC3 example watched failing against the pre-fix chevron, and the AC4 examples, which pass pre-fix, watched failing on mutations: the home example with the origin kept in one `sessionStorage` slot per record path instead of per history entry, the fresh-visit example with the `navigate` check removed
- ::V5:: `mise exec -- bin/rspec spec/system/members_list_spec.rb spec/system/member_roles_page_spec.rb spec/system/member_detail_spec.rb` passes, the AC2 and AC3 examples watched failing with `back_to_list: true` dropped from `app/views/members/show.html.erb`, and the AC4 example watched failing with the `navigate` check removed
- ::V6:: `mise exec -- bin/rspec spec/styleguide` passes, since `bin/ci` never runs it and the styleguide draws the header and the page header
- ::V7:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see how the return feels on a phone, where the list redraws before it scrolls: that is the owner's look on the screenshots.

## Open questions

None.

## Settled

None yet.
