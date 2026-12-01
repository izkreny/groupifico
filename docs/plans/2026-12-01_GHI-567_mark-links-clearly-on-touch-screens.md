> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Plan: mark links clearly on touch screens (#567)

## Approach

Every inline text link drops daisyUI's `link-hover` and keeps the plain `link` it already carries, so it is underlined at rest on every device. daisyUI's `link` sets no colour, so today these links are the text's own colour and underlined only under a hovering pointer, which a phone never has (N1). The underline is the plain one in the text's colour, the mark the app's other links already wear (the to do reminder, a flash notice's link, Clear all) and the one the closest Mobbin screens show (AC2, below).

### Which links are inline

A link is inline when it sits among text that is not itself a link, and nothing around it says it is a target: no row or card it stretches over, and no button, tab, chip or menu shape. Run over every `link-hover` and every unclassed anchor in `app/views` and `app/helpers`:

- **Inline, underlined here:** the credits' names (`EventsHelper#event_credits`), the place on the event screen (`app/views/events/_event.html.erb`), the status history's updater in the timeline and in the table (`app/views/members/_status_history.html.erb`), and the place screen's map link, on the street or area line and on the name where neither was written (`app/views/addresses/_address.html.erb`).
- **Context-evident, left alone:** the titles stretched over a whole row or card (`events/_row`, `events/_next_up`, `members/_member`), the "Used by" and "Manages" lists' event names (`addresses/show`, `members/show`), which are list rows as the events list's are, and every anchor shaped as a button, tab, chip, menu item or card.
- **Out of scope:** the place link on an events row and a next-up card, which #566 turns to plain text (N3), and the mailers, whose links the mail client underlines.

### Why not `@media (hover: none)`

N1's narrower route loses on three counts. An unscoped rule on `.link-hover` would underline the stretched row titles too, and scoping it means a selector keyed on a utility class. `hover: none` reads only the primary pointer, so a touch laptop reports `hover` and would keep its links unmarked. And WCAG's F73 fails a mark that appears only on hover or focus on a desktop as well, since these links' colour is the text's own, so a desktop needs the underline as much as a phone does. The visible change is that a desktop underlines these links at rest too.

### What the design systems and Mobbin say (AC2)

GOV.UK, USWDS, GitHub Primer, IBM Carbon, Fluent 2, Atlassian, Polaris, Spectrum and Gestalt all underline an inline link at rest, and drop it only where context already says link, such as navigation or a list; none of them switches the mark by input type. Primer names a username inside a line of text as a link that needs it, which is the credits' case. On Mobbin the closest screens underline a name inside a sentence in the text's own colour: The Atlantic's author byline and The New York Times' author notes. The citations go on the pull request.

### What a spec can see

The suite's `:chromium` cannot hover, which is exactly a phone's case, so an example reads each link's computed `text-decoration-line` at rest and needs no emulation. `prefer_colour_scheme` sets the theme before `visit`.

## Steps

- ::S1:: Drop `link-hover` from the inline links: `app/helpers/events_helper.rb`, `app/views/events/_event.html.erb`, `app/views/members/_status_history.html.erb` (timeline and table), `app/views/addresses/_address.html.erb` (name and line)
- ::S2:: In `spec/system/event_detail_spec.rb`, an event with a manager and a creator the member may open and a place: both credited names and the place read `underline` at rest, with no accessibility violations, in light and in dark, headed `# WHY: GHI-567 AC1, AC3.`
- ::S3:: In `spec/system/member_detail_spec.rb`, a member whose status history carries an updater: the timeline's updater reads `underline` on a phone in light and in dark, and the table's at a desktop width, each with no accessibility violations, headed `# WHY: GHI-567 AC1, AC3.`
- ::S4:: In `spec/system/address_detail_spec.rb`: a place's street line reads `underline` in light and in dark, and a place with neither street nor area underlines its name, each with no accessibility violations, headed `# WHY: GHI-567 AC1, AC3.`

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2026-12-01_GHI-567_mark-links-clearly-on-touch-screens.md` exits 0
- ::V2:: `python3 <skill-dir>/scripts/docs-check.py --root . --plans docs/plans docs/plans/2026-12-01_GHI-567_mark-links-clearly-on-touch-screens.md` exits 0
- ::V3:: `mise exec -- bin/rspec spec/system/event_detail_spec.rb spec/system/member_detail_spec.rb spec/system/address_detail_spec.rb` passes after `bin/rails tailwindcss:build`, with every S2-S4 example seen failing on `main`'s views, where each link reads `none`; where axe passes on `main`'s views too, the record says so, since no mutation of this change can turn it red
- ::V4:: `mise exec -- bin/rspec spec/helpers/events_helper_spec.rb` passes
- ::V5:: `mise exec -- bin/rspec spec/styleguide` passes, since `bin/ci` never runs it and the styleguide draws the place, an event and a status history
- ::V6:: `mise exec -- bin/ci` passes, browser suite included, which is AC4

The gates cannot see whether the underline reads as a link at a glance on a real phone, which is the owner's look in both themes.

## Open questions

None.

## Settled

- ::Q1:: Underline these links on a desktop too, rather than only where nothing hovers? Yes: the design systems underline inline links on every device, and F73 fails a hover-only mark on a desktop as well.
- ::Q2:: Underline the "Used by" and "Manages" event names here? No: those rows get their whole row as the link, like the events list's, in #576, since the screens see little traffic.
