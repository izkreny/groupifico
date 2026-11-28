> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: show who is coming on To do rows for event admins (#527)

## Approach

Each To do row renders the same `events/_counts` partial the next-up card renders, with `roster_link: true`, so the tags, their order and colours, the "no response requested" wording, the silence on an event with no registrations and the link to the unfolded roster are the card's by construction (AC1, AC2). `Event::Filter` decides whether the rows carry it, through a new `#whos_coming?` that holds on To do for a member `may_edit?` admits and nowhere else (N1, AC3, AC4), and `events/index` hands that answer to `events/_row`.

### No query per row

`Event#answer_counts` runs `registrations.group(:status).count`, one query per event (N2). It changes to tally the `registrations` association instead, which `Event.preloaded` loads for the list, the event screen and the styleguide, and which the group home's card loads through `Event#registration_for` before the counts render. Every screen that draws the counts therefore answers them from rows already in memory, and checked in `bin/rails runner`, the tally equals the grouped query and the `Registration.new(event:)` the roster and the card build stays out of the loaded target. The change preserves behaviour, so it lands first, as its own `refactor` commit, proven by the existing `#answer_counts` examples (AC5).

### One wrapper under the name

The row already puts the reader's question in a `list-col-wrap col-start-2` cell. daisyUI places every `list-col-wrap` on the row's second grid line, so a second wrapper for the line would land in the question's cell, so the line and the question share one wrapper, the line first as on the card, drawn when either has something to draw. The line draws only when the event has registrations, which the partial already decides and the wrapper asks of the loaded association.

### Prose that states the old rule

The `events/_row` header says a row carries no count tags, `events/_counts` says `roster_link` is for the next-up card, `Event#answer_counts` says it counts in one query, and the WHY in `GroupsController#show` says each card's counts are one grouped query. Each is rewritten with the code it describes. `docs/AUTHORIZATION.md` does not change: every column already sees each event's tally, under *See who is registered for an event, and their answers*, and the line only puts it on the list for the members To do already lists the waiting events for.

## Steps

- ::S1:: In `app/models/event.rb`, make `#answer_counts` tally `registrations.map(&:status)` instead of grouping in SQL, and rewrite its comment and the WHY above `@next_rehearsal` in `app/controllers/groups_controller.rb`. Commit alone as a `refactor`
- ::S2:: In `app/models/event/filter.rb`, add `#whos_coming?`, true when the tab is To do and `may_edit?` holds, with a WHY. In `spec/models/event/filter_spec.rb`, add under a new `describe "#whos_coming?"` that it holds on To do with `may_edit: true` (AC1), not on To do with `may_edit: false` (AC3), and not on Upcoming, Past or Canceled with `may_edit: true` (AC4), each headed `# WHY: GHI-527 ACn.`
- ::S3:: In `app/views/events/_row.html.erb`, add a `whos_coming: false` local and one `list-col-wrap col-start-2` wrapper holding `events/counts` with `roster_link: true` when `whos_coming` holds and the event has registrations, then the question where it is due, and rewrite the header. In `app/views/events/index.html.erb`, pass `whos_coming: @filter.whos_coming?`. Rewrite the `roster_link` sentence in the `app/views/events/_counts.html.erb` header
- ::S4:: In `spec/requests/events_spec.rb`, on To do: an owner sees under an event with two yeses, a requested response and a reserved place the line reading its tags in the card's order, each in its status ink, under an all-reserved event "No responses requested yet · 2 on the list", and under an event with no registrations no line (AC1); an administrator and an events administrator see the line (AC1); the owner's line links to the event with `responses=show` (AC2); a member holding no role and a members administrator, each with their response requested on an event with registrations, the manager of a waiting event with registrations, and a paused owner, see none (AC3); an owner sees none on Upcoming, Past or Canceled, each listing an event with registrations (AC4); and an owner's To do of three waiting events with registrations reads the `registrations` table in one statement of its own, the preload (AC5). Each is headed `# WHY: GHI-527 ACn.`
- ::S5:: In `spec/system/events_list_spec.rb`, add that pressing an events administrator's To do line lands on the event screen with the roster unfolded (AC2), that a row carrying both the line and the reader's question draws the line above the question with neither overlapping, and that an administrator's To do with lines passes axe in organic and in organic-dark

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-11-28_GHI-527_show-who-is-coming-on-to-do-rows.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-11-28_GHI-527_show-who-is-coming-on-to-do-rows.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/models/event_spec.rb spec/models/event/filter_spec.rb` passes. The existing `#answer_counts` examples pass on S1 unchanged. AC1's `#whos_coming?` example is seen failing on the pre-fix filter, AC3's on `#whos_coming?` returning the To do check alone, and AC4's on it returning `may_edit?` alone
- ::V4:: `mise exec -- bin/rspec spec/requests/events_spec.rb` passes. AC1's and AC2's examples are seen failing on the pre-fix row, AC3's no-role, members administrator and manager examples on `#whos_coming?` returning the To do check alone, AC3's paused owner on `EventsController#index` handing in `may_edit: true` rather than asking the policy, AC4's on `#whos_coming?` returning `may_edit?` alone, and AC5's on S3 with S1 reverted
- ::V5:: `mise exec -- bin/rspec spec/system/events_list_spec.rb` passes. AC2's example is seen failing on the pre-fix row, the overlap example on the line in a second `list-col-wrap col-start-2` of its own, and each axe example on the line's link rendered with no content
- ::V6:: `mise exec -- bin/rubocop` over the changed Ruby files exits 0
- ::V7:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether the line reads well under a row on a real group's To do, on a phone and on a desktop, which is the owner's to judge on screen.

## Open questions

None.

## Settled

- ::Q1:: Should a To do row's Who's coming line and question span under the answer icon and pencil, so they have more room? Settled by the owner in the terminal: no. They stay in the name's column, as lists keep their lower content in the title's column while only cards run it full width, and spanning gained about 48px at 390px without changing what wraps.
- ::Q2:: Should the Yes, Maybe and No buttons take a line each when all three do not fit, rather than splitting two and one? Settled by the owner in the terminal: yes, wherever they are drawn, added to #527 as AC6.
- ::Q3:: Does the To do row's Who's coming line keep the people icon the next-up card leads it with? Settled by the owner in the terminal: no. The events list's middle column carries no icons, so on a row the line starts with its words, while the card, whose every fact line is led by an icon, keeps it.
- ::Q4:: Should the row's status icon, answer icon and pencil move off the centre of the name and meta lines as the row grows? Settled by the owner in the terminal: no. They stay centred on those two lines, which is Material 3's rule for a two-line item, and centring them on the whole row would carry the pencil down beside the answer buttons, away from the name it edits.
- ::Q5:: Do the next-up card and the event screen keep the tag groups and the one-block wrapping the shared `events/_counts` brings them? Settled by the owner in the RF3 and RF4 threads: yes, keep it, added to #527 as AC7, so the To do row keeps reading exactly as the card.
