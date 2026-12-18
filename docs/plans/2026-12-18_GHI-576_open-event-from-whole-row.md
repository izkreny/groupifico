> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: open place and member events from the whole row (#576)

## Approach

Each list's name link takes the events list's stretch, `after:absolute after:inset-0`, beside the `link link-hover block` it keeps (N2). daisyUI's `list-row` is `position: relative`, so the link's `::after` covers the row, and a press on the date or on the row's empty right column lands on the link. Neither row carries a control, so nothing needs lifting above the overlay with `relative z-1` as the events list's pencil does. Each row keeps its one link, so a screen reader and the Tab order meet nothing new (AC3).

The two rows stay where they are, one in `app/views/addresses/show.html.erb` and one in `app/views/members/_events.html.erb`, rather than rendering `app/views/events/_row.html.erb`. That partial would bring the status icon, the place, the member's registration and the pencil, which the issue does not ask for; it asks for the row's press.

`app/views/members/_events.html.erb` draws the Created tab as well as Manages, so Created rows open their event from anywhere too. That is the same list shape on the same screen, and leaving one tab behind would make two tabs of one screen press differently.

### What a spec can see

A press on a covered element is sent by its coordinates through `page.driver.browser.mouse.click`, as `spec/system/events_list_spec.rb` does, because Cuprite refuses to click an element something else covers, and being covered by the link is the point. The phone examples press the date; the desktop examples press the row's empty right column, at its right end and its vertical centre, which on `main` is a part of the row nothing covers.

## Steps

- ::S1:: In `app/views/addresses/show.html.erb`, add `after:absolute after:inset-0` to the Used by name's link, and extend its `WHY:` comment with why the link is stretched over the row
- ::S2:: In `app/views/members/_events.html.erb`, the same for the Manages and Created name's link
- ::S3:: In `spec/system/address_detail_spec.rb`, pressing a Used by row's date on a phone lands on its event, headed `# WHY: GHI-576 AC1.`, and pressing the row's empty right column on a desktop lands on its event, headed the same
- ::S4:: In `spec/system/member_detail_spec.rb`, the same two presses on a Manages row, each headed `# WHY: GHI-576 AC2.`
- ::S5:: In `spec/requests/addresses_spec.rb` and `spec/requests/members_spec.rb`, each Used by and Manages row carries one link to its event, named by the event, headed `# WHY: GHI-576 AC3.`
- ::S6:: In `spec/system/address_detail_spec.rb`, the place screen with a Used by event has no accessibility violations in light and in dark, headed `# WHY: GHI-576 AC4.`; and in `spec/system/member_detail_spec.rb`, the existing Manages-tab examples in light and dark name `GHI-576 AC4` beside `GHI-594 AC13` in their `WHY:` lines

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-18_GHI-576_open-event-from-whole-row.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-18_GHI-576_open-event-from-whole-row.md` exits 0
- ::V3:: `bin/rspec spec/system/address_detail_spec.rb spec/system/member_detail_spec.rb` passes after `bin/rails tailwindcss:build`, with S3's and S4's examples seen failing on `main`'s views, where the press lands on no link, and S6's new examples seen failing on the Used by date mutated to `text-base-content/30`, after a stylesheet rebuild so the mutated class paints
- ::V4:: `bin/rspec spec/requests/addresses_spec.rb spec/requests/members_spec.rb` passes, with S5's examples seen failing on each row's date mutated into a second link to its event
- ::V5:: `bin/rubocop spec` and `node_modules/.bin/herb-lint --ignore-disable-comments app/views/addresses/show.html.erb app/views/members/_events.html.erb` exit 0
- ::V6:: `bin/ci` passes, browser suite included, which is AC5

The gates cannot see how a press feels under a finger on a real phone, nor whether the name's underline on hovering anywhere on the row reads well on a desktop; both are as on the events list, and the owner's to judge.

## Open questions

None.

## Settled

None yet.
