> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: let members answer a reserved place (#538)

## Approach

`app/views/events/_response.html.erb` draws its row only when `registration.response_due? || registration.answered?`. Across the five statuses that clause is false in exactly one case, a `reserved` place on an event that has not ended, so deleting it is the whole change: the event screen and the group home's hero card, which render the partial for whatever registration the member holds, start asking "Are you coming?" with Yes, Maybe and No (AC1, AC2). The hero card asks whatever the rest of the list holds, because nothing in the partial reads anybody else's registration (AC2).

The events list row keeps its own guard, `response_due = registration&.response_due? && event.open_to_answers?` in `app/views/events/_row.html.erb`, and renders the partial only under it, so a reserved row stays an icon; To do reads `Event.awaiting_answer_from`, which this branch does not touch (AC3). `allowed_to?(:update?, registration)` stays in the partial's condition, and the paused pre-check refuses `update?`, so a paused member still gets no buttons (AC4). `Registration#response_due?` and `EventsHelper#answer_prompt` are untouched, so an ended event still asks "Did you go?" on the event screen and the past list; the hero card never shows an ended event, since `Group#featured_event` reads `current_and_upcoming` (AC5).

### Why not a local the two callers pass

N2 asks for the reserved case to be admitted by the two callers that ask and not by the row. Deleting the clause gets the same screens with no new local and no caller edit, because the row already decides for itself when to render the partial; a flag would only restate the row's guard from the other side.

### The comment that becomes false

The partial's header says a `reserved` registration draws nothing until the event ends. It is rewritten to say that the partial asks a reserved place too, and that the events list row is what keeps it there an icon, through its own guard.

## Steps

- ::S1:: In `spec/requests/events_spec.rb`, under `GET /groups/:group_id/events/:id` as a plain member, add an example finding "Are you coming?" and the yes, maybe and no buttons posting to the member's own registration on an upcoming event where their place is reserved, headed `# WHY: GHI-538 AC1.`
- ::S2:: In `spec/requests/groups_spec.rb`, beside the hero card's answer examples, add an example asking a member whose place is reserved while every registration on the event is reserved, and one asking them while another member's response is requested, each headed `# WHY: GHI-538 AC2.`
- ::S3:: In `spec/requests/events_spec.rb`, head the existing "shows a reserved place as an icon on a compact row, with nothing to answer" example with `# WHY: GHI-538 AC3.`, and add one under the To do context finding "Nothing to do." for a member whose only place is reserved on an upcoming event, headed the same
- ::S4:: In `spec/requests/events_spec.rb`, under the paused member's event screen context, add an example finding no "Are you coming?" for a paused member's reserved place; in `spec/requests/groups_spec.rb`, beside "leaves the pills out for a paused member", add the same for the hero card; each headed `# WHY: GHI-538 AC4.`
- ::S5:: In `spec/requests/events_spec.rb`, head the existing "puts whether they went to a held place, with yes and no only" example on the event screen and "puts whether they went to a held place and a question, with yes and no only" on the past list with `# WHY: GHI-538 AC5.`
- ::S6:: In `spec/system/event_detail_spec.rb`, add an example where a member whose place is reserved presses Yes on the event screen, lands back on it and sees Yes as the chosen answer, with `be_accessible`, headed `# WHY: GHI-538 AC1.`
- ::S7:: In `app/views/events/_response.html.erb`, delete `(registration.response_due? || registration.answered?)` from the condition and rewrite the header comment per *The comment that becomes false*

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-11-28_GHI-538_let-members-answer-a-reserved-place-where-they-look.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-11-28_GHI-538_let-members-answer-a-reserved-place-where-they-look.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/requests/events_spec.rb spec/requests/groups_spec.rb` passes, with S1's and S2's examples seen failing on the pre-fix `_response` condition; S3's on `_row` rendering the partial without its `response_due` guard and on `Event.awaiting_answer_from` adding `reserved` to the upcoming statuses; S4's on `_response` dropping `allowed_to?(:update?, registration)`; S5's on `EventsHelper#answer_prompt` returning "Are you coming?" whatever the event
- ::V4:: `mise exec -- bin/rspec spec/system/event_detail_spec.rb` passes, with S6's example seen failing on the pre-fix `_response` condition
- ::V5:: `mise exec -- bin/rubocop spec/requests/events_spec.rb spec/requests/groups_spec.rb spec/system/event_detail_spec.rb` exits 0, and `node_modules/.bin/herb-lint --ignore-disable-comments app/views/events/_response.html.erb` exits 0
- ::V6:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see how the hero card reads with "No responses requested yet" directly above "Are you coming?", and for an owner with Request responses between them, which is the owner's to judge on screen.

## Open questions

None.

## Settled

None yet.
