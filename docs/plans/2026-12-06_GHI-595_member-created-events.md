> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: show the events a member created (#595)

## Approach

### One row, two panels (N2, N3)

The Created panel draws the row the Manages panel draws, so the row moves into `app/views/members/_events.html.erb` (new) first, as a behaviour-preserving commit with no spec change. Its locals are the section's id and label and the events, and the Manages panel renders it as `section#manages` named "Manages", exactly the markup it draws today, so the existing Manages request and system examples are the refactor's proof. #576 is still open, so the row is today's: the trimmed name links to the event and the start sits under it.

### The tab (AC1 to AC4)

`MembersController#show` loads `@created_events = @member.created_events.order(:starts_at)`, the shape N2 names. Every event a member created belongs to their own group, since the creator is a member of the event's group, so the association needs no further scope. It reads the rows off the member's own `has_many`, which `.agents/testing.md` measures as not strict, and the row reads only columns of the event.

`member_tabs` in `app/helpers/members_helper.rb` takes `created_events:` and counts it between Manages and Status history. The order of that count hash is both the tab order and which tab opens first, so placing it there is what makes Created open when Manages is not drawn (AC4), and the existing rule that a tab with nothing in it is not drawn is what hides it for a member who created nothing (AC2). `MEMBER_TABS` names it "Created", counting "event", so it reads "Created (2)" and is named "Created (2 events)". The page renders `members/_events` as `section#created` named "Created" when it is the open tab.

Who may see the tab is who may see the page: the events list is the group's own and `show?` already admits every member, so no rule changes.

### Specs

Every new example names its criterion as `GHI-595 AC{n}` in its `WHY:` comment, which is what the criteria gate searches for. The event factory mints its own creator and leaves the manager empty, so each example sets `creator:` and `manager:` itself and never uses the event's `:with_all_attributes` trait, which makes the creator the manager.

- **`spec/requests/members_spec.rb`, viewed by a member holding no role:** the Created tab drawn with its count (AC1); a member who manages an event someone else created shows no Created tab (AC2); with Created picked on a member who also manages an event, its panel lists the created events soonest first, created out of order, each linking to its event (AC3); a member who created events and manages none opens on Created, its panel drawn alone (AC4).
- **`spec/requests/members_spec.rb`, viewed by a members administrator:** Manages, Created and Status history drawn in that order, each with its name, count and path (AC1).
- **`spec/system/member_detail_spec.rb`:** axe over the member page with all three tabs drawn and Created open on a phone, once in organic and once in organic-dark, each asserting `#created` beside `be_accessible` (AC5).

Out of scope: opening an event from its whole row (#576) and what happens to a departed creator's events (#143).

## Steps

- ::S1:: Move the Manages row into `app/views/members/_events.html.erb` (new) and render the Manages panel from it, as a refactor commit with no spec change
- ::S2:: Load `@created_events`, draw the Created tab between Manages and Status history, and draw its panel from `members/_events`, with request examples for AC1 to AC4
- ::S3:: Add the accessibility examples for the member page with the Created tab open in organic and organic-dark, for AC5

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-06_GHI-595_member-created-events.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-06_GHI-595_member-created-events.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/requests/members_spec.rb` passes after S1 with no spec changed, and after S2; the AC1, AC3 and AC4 examples were watched failing on the code before S2, and the AC2 example, which passes there, was watched failing on a mutation that draws the Created tab whatever its count
- ::V4:: `mise exec -- bin/rspec spec/system/member_detail_spec.rb` passes after `bin/rails tailwindcss:build`; both AC5 examples were watched failing on the code before S2, where `#created` is never drawn
- ::V5:: `mise exec -- bin/ci` passes, browser suite included

The gates cannot see whether the three-tab row reads well on a phone; that is the owner's look on the PR's screenshots, and the page is walked headless in both themes before the handoff.

## Open questions

None.

## Settled

None yet.
