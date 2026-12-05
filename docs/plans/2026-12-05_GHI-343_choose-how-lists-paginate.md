> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Choose how lists paginate

Issue #343, a spike. Its deliverable is an ADR recording the choice and what was weighed, with the implementation issues it unblocks opened in the tracker.

## What the record is written from

The owner's comment on #343 had already settled which lists page and how: every events tab pages 10 at a time behind a "Load more" button, the members list pages only its Inactive tab the same way, and the groups list does not page. The spike was left to choose the mechanism, and four research passes informed it, each reading source rather than recalling it:

- the reference Rails corpus (the 37signals applications, edge Rails and the real-world-rails collection), first for how a "Load more" is built with kaminari and with geared_pagination, then for how apps keep one correct while rows leave the list between two clicks
- Mobbin, for how shipped event and member lists word, place and end a "Load more", and whether any pairs it with "Load all"
- design systems and UX research (NN/g, Baymard, Primer, GOV.UK, NYC, BBC GEL, WCAG 2.2, the Turbo source this app locks), for what a correct "Load more" must do: label, loading state, focus, announcement, end state, Back
- the kaminari, geared_pagination and pagy projects themselves, for what each supports and how recently each released

## Decided with the owner

These were settled in the session that wrote this plan, and the ADR records each with its reasons:

- A hand-written cursor in the shape of Feedbin's stable-pagination concern, and no pagination gem: the "Load more" link carries the last shown row's `starts_at` and `id`, and the next 10 come from one row-value comparison, flipped per sort direction. Offset paging (kaminari) skips an event whenever answering removes a row from a filtered list; pagy's keyset mode is unused across the corpus and still leaves the reload query to write.
- Each click appends the next 10 below the rows already shown, with no "Load all" button, no "Showing N of M" line and no count in the label.
- Each click replaces the URL with one carrying the cursor, and a full request renders every row up to it, so reload and Back keep what was loaded while both list pages stay exempt from Turbo's cache.
- To do pages like every other events tab, and the members Inactive tab pages by the same cursor once its name sort moves into SQL.

## Steps

- ::S1:: Write `docs/adr/2026-12-05_list-pagination_0009.md` (new) in the shape of the ADRs beside it, Accepted, carrying the decisions above, the alternatives weighed (offset with kaminari or geared_pagination, pagy keyset, geared_pagination's `ordered_by:`, the client sending its row count, re-rendering rows 1 to N, not paging To do), the accessibility requirements, and the work an implementation owes: the filter sheet's count read from the tab's total, `id` as the last order column, and the members name sort moved into SQL
- ::S2:: Open the implementation issues the ADR unblocks, kept small: one for the events list across its four tabs, one for the members Inactive tab, each citing the ADR
- ::S3:: Open the follow-up #343's D4 asks for, trimming the preloads in `EventsController#set_event` and `MembersController#set_member` to what each action reads
- ::S4:: Run the gates below

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-05_GHI-343_choose-how-lists-paginate.md`
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-05_GHI-343_choose-how-lists-paginate.md docs/adr/2026-12-05_list-pagination_0009.md`, once S1 has written the ADR
- ::V3:: `bin/ci`, the repository's one local gate
- ::V4:: `gh pr checks` green on `lint`, `scan_js`, `scan_ruby` and `test`

None of these gates can read whether the ADR states the decisions faithfully, or whether the issue bodies match it, which is the owner's judgement on the diff and on the issues. S2 and S3 produce no diff, because an issue body is not a file.

## Open questions

None. Every choice was settled with the owner before this plan was written.
