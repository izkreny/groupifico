> 🤖 Written by AI --- read/modified by izkreny! 🤓

# Show an event's short address in its map link

Issue #522. An event's screen shows its place as a name alone, linked to an outside map. The short address joins it on a second line, and both lines become one link.

## Approach

The row in `app/views/events/_event.html.erb` draws one link holding two block spans, the name and the short address. Block spans rather than a line break, so a long name wraps in its own box and the address always starts a new line. The icon moves from the row's middle to the first line, because the row is now often two lines tall.

`AddressesHelper#address_short` builds the second line from the street, its number, the city and, for a place abroad, the country code. It takes the group's own address as an argument, so the helper reads nothing it was not handed. `AddressesHelper#address_summary` stays as it is: the group form draws it, postal code included.

`Address#name_only?` answers whether every other field is empty. It is a question about the record, so it lives on the model, and the view picks between plain text and the link with it.

`AddressesHelper#address_map_url` gains the country code at the end of its written query. A place with coordinates is still searched by them alone.

## Assumptions

- The two countries are compared as the codes stored, so "hr" and "HR" count as different. The field is free text until #106 brings real country data.
- A place whose only other field is its postal code or state is a link with no second line, because the short address has neither.
- No preload is added, unlike what N5 on the issue suggests. The event screen finds its event through the group it already holds, so the group's address is one query for the page and never one per row. `Event.preloaded` serves the lists, which draw no address line.
- The group home's card and the events list keep the name alone, and the place's own screen changes only through the map search it shares.

## Steps

- ::S1:: Add `Address#name_only?` in `app/models/address.rb`, with its examples in `spec/models/address_spec.rb`
- ::S2:: Add `AddressesHelper#address_short` and the country in `AddressesHelper#address_map_url`, with their examples in `spec/helpers/addresses_helper_spec.rb`
- ::S3:: Draw the two-line link, or the plain name, in `app/views/events/_event.html.erb`, with request examples in `spec/requests/events_spec.rb` for the one link, for a place abroad and for a place that is only a name
- ::S4:: In `spec/system/event_detail_spec.rb`, assert that the address starts on its own line and that a long name is drawn whole on a phone, and give the existing examples that look for the place's link an address to link
- ::S5:: Run the gates below

## Verification

- ::V1:: `python3 <skill-dir>/scripts/plan-check.py docs/plans/2027-01-01_GHI-522_event-place-link.md`
- ::V2:: `bin/rspec spec/models/address_spec.rb`, with the examples watched failing with `name_only?` answering `true` and then `false` for everything
- ::V3:: `bin/rspec spec/helpers/addresses_helper_spec.rb`, with the map search's country example watched failing on the code before S2, and the short address's examples watched failing on mutations of `address_short`: the postal code added, the blank parts kept, the country always drawn, the country never drawn, and the check for a missing group country removed
- ::V4:: `bin/rspec spec/requests/events_spec.rb spec/requests/addresses_spec.rb`, with the examples for the one link, the place abroad and the plain name watched failing on the code before S3
- ::V5:: `bin/rspec spec/system/event_detail_spec.rb`, with the new line's example watched failing with the spans' `block` class removed, and the long name's watched failing with `truncate` on the name
- ::V6:: `bin/rspec spec/styleguide`, since the styleguide draws the same partial and `bin/ci` never runs it
- ::V7:: `bin/ci`, the repository's one local gate, browser suite included
- ::V8:: `gh pr checks` green on `lint`, `scan_js`, `scan_ruby` and `test`

None of these gates can judge whether two underlined lines read as one link; that is the owner's to read on screen.

## Open questions

None. The choices this plan makes on its own are under `## Assumptions`.
