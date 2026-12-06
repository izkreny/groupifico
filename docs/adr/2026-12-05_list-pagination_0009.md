> 🤖 Written by AI --- read/modified by izkreny! 🤓

# 0009. List pagination

## Status

Accepted, 2026-12-06.

Records what #343 decided about how the long lists page, so the implementation issues cite this file rather than each carrying the reasoning. Which lists page, and that a "Load more" button pages them, the owner settled on #343 before the spike began; the spike chose the mechanism, and the owner settled each choice below in the session that wrote it.

## Context

Nothing pages today: `EventsController#index` and `MembersController#index` load every row a tab holds, and the `Gemfile` carries no pagination gem. One group in production already holds about 400 past events.

The owner's scope, from #343: every events tab (Upcoming, Past, To do, Canceled) shows its first 10 events and a "Load more" button below the list for the next 10. The members list loads every member on its Active, Paused and Invited tabs and pages only Inactive, 10 at a time with the same button. The groups list does not page.

Three facts about the lists shape the choice:

- **Rows leave a list while it is being read.** On To do, and on any tab with the "Not answered" filter on, answering an event in place takes it off the list at once (`spec/system/events_list_spec.rb:433`). An event that ends moves from Upcoming to Past on the clock alone, and confirming, cancelling, deactivating or reactivating moves rows between tabs.
- **Every tab already ends in an order.** `Event::Filter` orders Upcoming and To do by `starts_at` ascending and Past and Canceled by `starts_at` descending (`app/models/event/filter.rb`), with no tiebreaker. `MembersController#index` sorts in Ruby by `full_name`, which falls back to the address's local part when the profile has no name (`app/models/user_profile.rb`), so the members list has no SQL order to page by.
- **Both list pages are exempt from Turbo's cache** (`app/views/events/index.html.erb:3`, `app/views/members/index.html.erb:3`), so Back asks the server for the list as it stands rather than restoring the filter sheet's unapplied picks and a count answering in place has since redrawn (#460, built in #471 and copied to members in #486). Back therefore loses whatever "Load more" appended, unless the URL can rebuild it.

## Decision

### A cursor, not an offset

The "Load more" link carries the last shown row's sort values, and the next page is the 10 rows after them: `where("(starts_at, id) > (?, ?)", starts_at, id)` on the ascending tabs and `<` on the descending ones, each tab ordered by `starts_at` then `id` in one direction.

An offset counts rows to skip, so a list that loses a row between two clicks loses one more row from the reader's view: answer 3 of the first 10 on To do and "Load more" skips 3 events, and To do exists to be answered. A cursor names a position instead, so a row that leaves above it changes nothing below it.

This is what the reference apps do where a list changes while it is read. Feedbin's stable-pagination concern opens on this exact bug, entries marked read while the reader scrolls, and fixes it with a row-value cursor of the last row's date and id, one comparison flipped per sort direction; Discourse, Chatwoot, GitLab, Mastodon and Gumroad page their changing lists by a cursor, and Campfire pages its message history by a `before`/`after` message without a tiebreaker. Of about 21 apps surveyed with an appending list, about 9 page some list by a hand-written cursor, and none of the about 12 on offset corrects its offset after a row leaves.

`id` is the last order column on every tab, because `starts_at` is not unique and a cursor on a column with ties skips the rows that share the boundary value. SQLite evaluates row values: 3.54.1, through the app's own `sqlite3` gem, answers `(1, 2) < (1, 3)` true and `(2, 1) < (1, 9)` false.

### No pagination gem

A cursor here is one `where` per sort direction and a `limit(10)`, which a gem would wrap rather than remove:

- **kaminari** pages by offset only; its one related option, `without_count`, drops the total.
- **geared_pagination**, the 37signals choice, pages by offset by default. Its cursor mode, `ordered_by:`, refuses a relation that already carries an order, as every tab's does, and the gem's last release was 1.2.0 in November 2023. One app in the corpus uses that mode.
- **pagy** has a keyset paginator that reads the order off the relation, but no app in the corpus uses it, and it answers only "the page after X": the reload below needs "every row up to X, then the page after it", which is ours to write either way.

### Ten at a time, appended

Each click appends the next 10 below the rows already shown, and the button disappears once nothing follows. The label is "Load more", in sentence case, as the owner's own scope writes it. There is no count in the label, no "Showing N of M" line beside it, and no "Load all" button: the tab label already carries the total, and on Mobbin none of 19 "show all" buttons sits beside a "Load more", while NN/g caps a View All page at about 100 items, a quarter of the Past list in production.

The button is centred under the last row in a secondary style, full width on a phone, which is how the closest shipped web lists place it (Fresha, Databricks, OpenAI and Elicit all label it "Load more").

### Reload and Back keep what was loaded

Each click replaces the current history entry with the URL it fetched (`data-turbo-action="replace"`), which Turbo writes as the frame's `src`: the tab's URL plus the cursor of the last row shown before the click. A frame request for that URL renders the 10 rows after the cursor; a full request renders every row up to the cursor and then the 10 after it, which is exactly what the reader sees once the click has landed. Reload, Back and a shared link therefore show the rows the reader had, and both pages stay exempt from Turbo's cache, so neither problem #460 fixed comes back.

The filter sheet's count is a second Turbo Frame on the same URL, so the list's branch keys on its own frame's id rather than on `turbo_frame_request?` alone. Tab and chip links come from `params_with` in each filter, the chips' Clear all from `ListFilter#cleared`, and the sheet's Clear all is a button that unticks its picks in a form with no cursor field, so none carries a cursor and switching tab or filter starts again at the top. A cursor that matches nothing renders the top of the list.

### Which lists page

Every events tab pages, To do included: the cursor removes the skip that made To do a question, and To do rarely holds more than 10 events, so one code path costs nothing there. The members list pages its Inactive tab only, by the same cursor, once every members tab sorts in SQL by a stored ICU sort key, #614.

Today's Ruby sort compares bytes, so every name starting with Č, Ć, Đ, Š or Ž lands after Z, and neither SQLite's built-in `lower()`, which folds ASCII only, nor Ruby's `downcase` changes that. Each member instead carries a key computed in Ruby with `ffi-icu`'s Croatian collator, `ICU::Collation::Collator.new("hr").collation_key(full_name)`, stored as a BLOB and indexed with `id`, and recomputed when the name or the address it falls back to changes. Run against ICU 78, it sorts Cvitan, Čačić, Ćurić, Dukić, Džaja, Đurić, Lukić, Ljubić, Novak, Njegovan, Sabo, Šarić, Zorić, Žužul, with dž, lj and nj as single letters. SQLite compares BLOBs byte by byte, so `ORDER BY` and the cursor `(sort_key, id) > (?, ?)` need nothing registered on the connection; a measured walk planned as an index search and returned the full order exactly.

ICU sort keys may change between ICU versions, so a re-key task runs when `ICU::Lib.version` differs from the version the keys were made with; a stale key mis-orders rows but never corrupts the index. Production runs Debian trixie's `libicu76`, which the image installs, while development and CI run ICU 78, so a database copied between them is re-keyed. The key sits on the member because it is a group's ordering: the collation locale is `"hr"` today, and ICU carries the rules for every CLDR locale, so a French or German group changes only that argument and re-keys.

### What a correct "Load more" does

- It is a link styled as a button, never `button_to`: Turbo sets the native `disabled` on a submitting button, which drops focus. Its accessible name is its visible text, with no `aria-label` replacing it (WCAG 2.2, 2.5.3).
- While a page loads it stays focusable, carries `aria-disabled="true"` and daisyUI's `loading loading-spinner`, and ignores repeat clicks.
- One visually hidden `role="status" aria-live="polite" aria-atomic="true"` region sits in the page's initial markup, outside every frame a load replaces, and announces what loaded, such as "10 more events loaded" (WCAG 2.2, 4.1.3).
- Focus moves to the name link of the first new row, which every events row and member row starts with, as Primer and most accessibility guides recommend.
- New rows join the same list after the existing ones and before the button, so reading, focus and visual order agree; row links target the whole page, never the frame; and the next-page frame never carries `loading="lazy"`, which would make it infinite scroll.

## Alternatives considered

**Offset with kaminari, accepting the skip.** The owner's first choice for maturity, and kaminari is the better maintained of the offset gems. It was dropped once the To do skip surfaced, because the skip lands on the one tab built for answering.

**The browser counts its rows and sends the count as the offset.** It fixes the reader's own answers, but not a row someone else moves, and it has the browser report state the server already holds. No app in the corpus does it for a server-rendered list.

**Re-render rows 1 to N on every click.** It cannot skip, but it resends every loaded row on each click and has no precedent in the corpus; the owner dropped it as soon as it was named.

**Leave To do unpaged and keep offset elsewhere.** Fizzy does this for its unread notifications, capped at 500, but the "Not answered" filter would still skip on Upcoming and Past, and the cursor made the exception unnecessary.

**pagy's keyset paginator, or geared_pagination's `ordered_by:`.** Weighed under *No pagination gem*; neither removes the hand-written reload query, and the second cannot take the tabs' existing orders.

**A "Load all" button, or a count in the label.** Weighed under *Ten at a time, appended*.

**A collation registered on the connection, or SQLite's ICU extension, for the name order.** Either must be set up on every connection, so `rails dbconsole` and the bare `sqlite3` shell answer "no such collation sequence" on the sorted column, and an ICU upgrade leaves an index on it silently wrong until a `REINDEX`. The extension also has no openSUSE package, and the reference SQLite apps register neither.

**`twitter_cldr` for the sort key.** Pure Ruby with no system library, but its maintainer has lost access to the repository, its last release carries CLDR 46.1, and the maintained fork is unreleased and renames the sort-key method; its README admits it fails part of Unicode's collation tests.

## Consequences

**The filter sheet's count must stop reading the loaded rows.** `app/views/events/index.html.erb:9` passes `@events.load.size`, which `app/views/shared/_filter_form.html.erb:34` prints as "Show N events"; under paging that is the page's size. It reads the tab's total instead, which `@counts` already holds, and the members view's `@members.size` does the same on Inactive.

**Strict loading holds unchanged.** `ApplicationController#authorized_scope` appends `.strict_loading` (ADR 0007); the cursor adds a `where` and a `limit`, and each preload then runs one `IN` query over the page's ids.

**A row that arrives above the cursor shows on the next reload, never as a repeat.** An event created earlier in a tab's order, or one that ends and joins the top of Past, is outside the next page; it appears when the list is next loaded from the top.

**The cursor carries `starts_at` at full precision.** SQLite stores the time as text, so a cursor value rounded to the second would compare unequal to its own row; the implementation passes the time back at the precision stored, and a spec proves the boundary row appears exactly once.

**The production image gains `libicu76` and the bundle gains `ffi-icu`.** Both are #614's, with the members' sort-key column and the re-key task, and whichever of #614 and #536 lands second runs that task, since #536 changes the name the key is computed from.

**#343's D4 is unblocked.** Once a page loads 10 rows, trimming the preloads in `EventsController#set_event` and `MembersController#set_member` to what each action reads is its own issue.
