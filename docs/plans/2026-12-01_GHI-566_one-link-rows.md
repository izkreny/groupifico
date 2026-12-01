> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: keep rows and the hero card to one link (#566)

## Approach

Each events list row, members list row and next-up card keeps its one stretched link, to its event or member, and its action buttons: Edit, Duplicate, the resend plane, Request responses and the answer buttons. Every other link on them goes, so a tap anywhere that is not an action button opens the row's own screen.

- **The location** on an events row and a next-up card becomes plain text: the row's `trimmed` call drops `:a`, `href:` and `target:` and stays a one-line trim, and the card's line becomes a `<p>` of the place icon and the name, like the status and when lines above it (AC1, AC2). The event screen's `events/_event` keeps its map link (AC3).
- **The Who's coming line** on a To do row and a next-up card becomes the plain `<p>` the line already is without `roster_link`, so `events/_counts` loses that local, its branch and its hover underline (AC5, AC6). With it goes the only way in to an event screen with its roster unfolded: the `params[:responses]` read in `events/show` and the `open:` local on `events/_roster_toggle`, which nothing else passes.
- **Call and Email** leave the members list row; the member screen keeps its own (AC7). With them gone the controls column holds the pencil or the resend plane and nothing else, so it renders only for a reader who manages, and a plain member's row draws no empty column.
- **All upcoming gigs** leaves the next gig's card: `events/_next_up` loses its `upcoming_gig_count` local, and `groups/show` stops passing it. The empty gig slot and the styleguide keep drawing `events/_upcoming_gigs` (AC8). `GroupsController#show` then counts the upcoming gigs only when no confirmed gig is ahead, since the empty slot is the count's one reader.
- **The WHY comments** that list what each partial lifts above its stretched link are rewritten with the code, per N6.

### What a spec can see

A request spec asserts which links a row or card carries. The tap is the system spec's: `hold_down` presses at an element's centre, so a press on the place or the Who's coming line lands on whatever is topmost there, which on `main` is the lifted link and after this change is the stretched one. Each tap example is therefore seen failing on `main`'s views by itself.

Specs for the links that go are deleted or rewritten to what stays, never turned into a check that the link is absent.

## Steps

- ::S1:: The location as plain text, in `app/views/events/_row.html.erb` and `app/views/events/_next_up.html.erb`. In `spec/system/events_list_spec.rb`, an example pressing the centre of a row's place and landing on the event, headed `# WHY: GHI-566 AC1.`; drop the place from "keeps every control on a row above the link to its event", and point the four row-trim examples at the place's span. In `spec/system/group_home_spec.rb`, rewrite "opens the map from the far end of the card's address line" to land on the event from there, headed `# WHY: GHI-566 AC2.`; drop the place from "keeps every control on the card above the link to its event", and repoint the two long-name examples' place selector. In `spec/requests/events_spec.rb`, "carries a row's whole event and place name in each link's title" reads the place's title off its span. Delete the row and card map examples in `spec/requests/addresses_spec.rb` and `spec/requests/groups_spec.rb`, and head the event screen's map example in `spec/requests/addresses_spec.rb` `# WHY: GHI-566 AC3.`
- ::S2:: The Who's coming line as plain text: drop `roster_link` from `app/views/events/_counts.html.erb` and its callers, the `params[:responses]` read from `app/views/events/show.html.erb` and the `open:` local from `app/views/events/_roster_toggle.html.erb`. In `spec/system/events_list_spec.rb`, rewrite "lands on the event with Who's coming unfolded from a To do row's line" to land on the event from a press on the line's tags, headed `# WHY: GHI-566 AC5.`, and repoint the line's other examples from `a[href$='responses=show']` and `have_link` to the line itself. In `spec/system/group_home_spec.rb`, fold the card's two roster examples into one landing on the event from a press on a tag, headed `# WHY: GHI-566 AC6.`, drop the line from the topmost list, and repoint the two tag-spacing examples. In `spec/requests/events_spec.rb`, `whos_coming_line` finds the line's `<p>`, the roster-link example goes, and so does "opens the roster when the hero card's responses link here"; in `spec/requests/groups_spec.rb` the card's roster-link example goes. `spec/system/event_detail_spec.rb`'s labelled-button example opens the roster with `open_roster`, and `spec/requests/registrations_spec.rb`'s Referer sample takes a query the app still reads
- ::S3:: Call and Email off the members list row in `app/views/members/_member.html.erb`, with the controls column drawn only for a reader who manages. In `spec/requests/members_spec.rb`, the call-and-email example becomes a manager's row carrying exactly the name and the pencil, an invited row the name and the plane, and the member screen still offering both, headed `# WHY: GHI-566 AC7.`. In `spec/system/members_list_spec.rb`, the topmost list keeps the pencil alone, "draws a row's icons at 20px, 20px apart" goes, the control-token example measures the pencil, and the long-name comments stop naming Call and Email
- ::S4:: All upcoming gigs off the next gig's card: drop `upcoming_gig_count` from `app/views/events/_next_up.html.erb` and `app/views/groups/show.html.erb`, count the upcoming gigs in `GroupsController#show` only when no confirmed gig is ahead, and rewrite the styleguide's footer-row comment in `app/views/styleguides/show.html.erb`. In `spec/requests/groups_spec.rb`, "ends the gig card with a link to the upcoming gigs" becomes the gig card's links being exactly the gig, Duplicate and Edit for an owner, headed `# WHY: GHI-566 AC8.`, and the count and 99+ examples move to the empty gig slot; `spec/requests/events_spec.rb`'s gig-filter example and `spec/system/group_home_spec.rb`'s gig-link and footer-row examples start from the empty slot
- ::S5:: The WHY comments and headers N6 names, rewritten in the commit that changes the code they describe

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-01_GHI-566_one-link-rows.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-01_GHI-566_one-link-rows.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/requests/events_spec.rb spec/requests/groups_spec.rb spec/requests/members_spec.rb spec/requests/addresses_spec.rb spec/requests/registrations_spec.rb spec/requests/styleguides_spec.rb` passes, with the AC7 and AC8 examples seen failing on `main`'s views; the AC3 example and AC7's member-screen half, which pass on `main`, seen failing with the link removed from `app/views/events/_event.html.erb` and Call removed from `app/views/members/show.html.erb`
- ::V4:: `mise exec -- bin/rspec spec/system/events_list_spec.rb spec/system/group_home_spec.rb spec/system/members_list_spec.rb spec/system/event_detail_spec.rb` passes after `bin/rails tailwindcss:build`, with the AC1, AC2, AC5 and AC6 press examples seen failing on `main`'s views, where the press lands on the map or the roster
- ::V5:: `mise exec -- bin/rspec spec/styleguide` passes, since `bin/ci` never runs it and the styleguide draws the rows, the hero card and the footer row
- ::V6:: `mise exec -- bin/ci` passes, browser suite included, which is AC4

The gates cannot see whether a row with fewer buttons still reads well on a phone, or whether losing Call and Email from the list costs a habit the members relied on; both are the owner's look.

## Open questions

None.

## Settled

None yet.
