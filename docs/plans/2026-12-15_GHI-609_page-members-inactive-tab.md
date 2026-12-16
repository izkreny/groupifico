> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: page the inactive members tab with load more (#609)

Issue #609 holds the acceptance criteria; ADR 0009 (`docs/adr/2026-12-05_list-pagination_0009.md`) holds the decisions, under *Which lists page* for this tab.

## Approach

The Inactive tab pages by the cursor #608 built for the events list, keyed on the stored sort key #614 added: the last shown member's `(sort_key, id)`, compared as a row value against `index_members_on_sort_key_and_id`. Active, Paused and Invited keep loading every member.

**One page class, two lists.** `Event::Page` already holds everything a cursor page does: the rows through the cursor plus the next 10, the next 10 alone, whether more follow, and the next cursor. Only three things differ per list: the column, how a cursor is written and how it is read back. So a behaviour-preserving `refactor:` commit lifts the shared part into `Page` (`app/models/page.rb` (new)), leaving `Event::Page` with its `starts_at` column and cursor format, and `Member::Page` (`app/models/member/page.rb` (new)) is the second subclass. Two subclasses exist the moment the feature lands, so this is no speculative generality. A sibling copy would be a second copy of the boundary logic that #608's review spent its tie and precision examples on.

**The cursor travels as hex, and is compared as a BLOB.** The key is binary, so the URL carries it as lowercase hex, `{hex}_{id}`. Read back, it is bound as `ActiveModel::Type::Binary::Data`, which the SQLite adapter quotes as `x'…'`. A plain Ruby string binds as a text literal. SQLite orders every TEXT value below every BLOB, so `(sort_key, id) > ('…', ?)` holds for every row and the next page would repeat the first. A rails runner on this branch printed both quotings, and a model example is watched failing with the plain-string bind.

**What #608 built is reused, not copied (N4).** `app/views/events/_load_more.html.erb` (delete) moves to `app/views/shared/_load_more.html.erb` (new) in the refactor commit, and `app/javascript/controllers/load_more_controller.js` and the `promoted_frame` layout are already list-neutral. The frame tag and the status region are one tag each, and their ids name the list they serve, so each list draws its own with its own ids. The members row's name link gains `data-load-more-target="name"`, which is what focus lands on. Without it the focus half of AC6 fails silently.

**Which tab pages is the filter's answer.** `Member::Filter#paged?` is true on Inactive alone. The controller builds a `Member::Page` only then, and answers the next-page frame only when the frame header names `members_next_page` *and* the tab pages. Any other request on that URL, the sheet's count frame included, gets the whole list. `Member::Filter#params_with` becomes public, as `Event::Filter`'s did in #608, so the link carries the open tab and filters plus `after`. Tab, chip and Clear all links never carry it.

**The sheet's count reads the tab's total (N3).** It is `@counts.fetch(@filter.tab, 0)` on every tab rather than on Inactive alone: one code path, the same number on the tabs that list everyone, and `0` on an empty tab, whose status `#counts` returns no key for.

## Specs for a list that changes under the pointer

The system examples follow the Determinism rules #691 added to `.agents/testing.md`:

- every press made before a layout or scroll read, and every Back, goes through `settled`;
- every row read waits first on a positive count, `have_css("#members_list > li", count: n)`;
- every row whose text or order is read gets a literal name, never Faker, since the order is the assertion.

The page fetch is held and failed through the same `window.fetch` wrappers the events examples use. Those move from `spec/system/events_list_spec.rb` into `spec/support/load_more_helper.rb` (new) in their own `test:` commit, so both files read one copy. AC2's Croatian order and AC3's leaving and joining rows are model examples, where the order is asserted against hand-written literals without a browser. A member leaves or joins the Inactive tab on another screen, not by a press on this list, so no browser example adds to them.

## Steps

- ::S1:: `refactor:` lift the cursor paging out of `Event::Page` into `Page` (`app/models/page.rb` (new)), each subclass naming its column and writing and reading its own cursor, and move `app/views/events/_load_more.html.erb` (delete) to `app/views/shared/_load_more.html.erb` (new). `spec/models/event/page_spec.rb`, `spec/requests/events_spec.rb` and `spec/system/events_list_spec.rb` pass unchanged, with no example added or edited.
- ::S2:: `test:` move `hold_next_pages` and `fail_the_next_page_once` from `spec/system/events_list_spec.rb` into `spec/support/load_more_helper.rb` (new), included for system specs; `spec/system/events_list_spec.rb` passes unchanged otherwise.
- ::S3:: `feat:` `Member::Page` (`app/models/member/page.rb` (new)) on `members.sort_key` ascending, its cursor `{hex}_{id}` read back through a guard that refuses an odd-length or non-hex key and bound as `ActiveModel::Type::Binary::Data`, and `Member::Filter#paged?` true on Inactive alone with `#params_with` made public. Examples in `spec/models/member/page_spec.rb` (new) cover:
  - the first page with "Load more" owed;
  - the next page;
  - AC2's order across the boundary with literal names, Cvitan, Čačić, Ćurić, Dukić, Džaja, Đurić, Lukić, Ljubić, Novak, Njegovan, Sabo and Šarić among them;
  - two members sharing a name at the boundary appearing once;
  - AC3's member leaving and member joining above the cursor shifting nothing below it;
  - a cursor that does not parse rendering the top.

  `spec/models/member/filter_spec.rb` gains `#paged?` on each tab.
- ::S4:: `feat:` `MembersController#index` builds the page on a tab that pages and renders `app/views/members/next_page.html.erb` (new) in the `promoted_frame` layout when the frame header names `members_next_page` and the tab pages. `app/views/members/index.html.erb` gets:
  - its rows through a `MembersHelper#member_rows`, and its title and cache exemption through `MembersHelper#members_list_head`, shared with the next page;
  - the list's `<ul>` id `members_list`;
  - the `load-more` controller on `#members`;
  - the frame with `shared/load_more`;
  - the `members_status` region;
  - the sheet's count from `@counts`.

  `app/views/members/_member.html.erb`'s name link gains the `name` target. Request examples in `spec/requests/members_spec.rb` cover:
  - AC1: Inactive's first 10 and a link carrying `after`; Active, Paused and Invited past 10 listing every member with no link;
  - AC3: a full render through a cursor after a member above it has left;
  - AC4: a full render through a cursor drawing every member through it plus the next 10, and the tab, chip and Clear all links on a paged list carrying no `after`;
  - the frame request rendering only the stream and the next link;
  - a frame request on Active, and from a member who does not oversee asking for Inactive, rendering the whole list;
  - the count frame's request rendering the whole page;
  - AC5: the Inactive tab label and the sheet's "Show N members" past one page;
  - AC6: the link's markup and the status region.

  System examples in `spec/system/members_list_spec.rb` cover:
  - AC1 and AC2: appending in order and dropping "Load more" after the last;
  - AC4: a reload, Back from a member, and the chevron returning to the loaded rows at the same scroll position;
  - AC6: the busy link and its spinner ignoring a second press, a failed load freeing it, a Ctrl-click leaving it free, focus on the first new member's name with "N more members loaded", and axe after a load in organic and organic-dark.

Every example that proves a criterion carries a `GHI-609 AC{n}` comment, one per criterion it proves.

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-15_GHI-609_page-members-inactive-tab.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-15_GHI-609_page-members-inactive-tab.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/models/event/page_spec.rb spec/models/member/page_spec.rb spec/models/member/filter_spec.rb` passes. `Member::Page` is new, so each of its examples is watched failing on a mutation of it:
  - the next-page example with the cursor bound as a plain string instead of `Binary::Data`;
  - the AC2 example ordered by `id` alone;
  - the tie example with `id` dropped from the comparison;
  - the AC3 example with an offset in place of the cursor;
  - the unparseable-cursor example with the guard removed;
  - the first-page example with the `SIZE + 1` probe cut to `SIZE`.

  `#paged?` is watched failing answering true on every tab. `spec/models/event/page_spec.rb` passes unchanged across S1.
- ::V4:: `mise exec -- bin/rspec spec/requests/members_spec.rb spec/requests/events_spec.rb` passes. The AC1 Inactive, AC3, AC4 full-render, frame-request and AC6 markup examples are watched failing against the pre-fix `MembersController#index`, which renders every member and no link. The examples that pass pre-fix are watched failing on a mutation:
  - the unpaged-tab AC1 example with `#paged?` true on every tab;
  - the Active and non-overseer frame examples with the branch keyed on the frame id alone;
  - the tab, chip and Clear all example with `after` merged into `params_with`;
  - the count frame example with the branch keyed on `turbo_frame_request?`;
  - the AC5 examples with the sheet passed the page's row count.
- ::V5:: `mise exec -- bin/rspec spec/system/members_list_spec.rb spec/system/events_list_spec.rb` passes. Every new members example is watched failing against the pre-fix list, which has no "Load more" to press, and the AC6 focus example is also watched failing with the `name` target removed from `app/views/members/_member.html.erb`.
- ::V6:: `mise exec -- bin/rspec spec/styleguide` passes, since `bin/ci` never runs it and an `app/views/shared/` partial moves
- ::V7:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether "Load more" under the Inactive tab reads as the events list's does, centred under the last row and full width on a phone. That is the owner's look on the screenshots.

## Open questions

None.

## Settled

None yet.
