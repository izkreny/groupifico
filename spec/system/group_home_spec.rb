require "rails_helper"

# Only what a browser adds. Which of the two states a reader gets, and which controls each offers
# whom, is `spec/requests/groups_spec.rb`'s assertion, and per the duplication rule in
# `.agents/testing.md` none of it comes back here. The chrome above the screen - the mark, the
# switcher, the tabs - is `spec/system/group_shell_spec.rb`'s and is not repeated either.
#
# What no request spec can reach: whether either state paints at all, whether the card's lit pill is distinguishable from its neighbours, how the card is spaced and whether it fits, and where pressing one of its controls lands.
#
# The paint targets are surfaces the matcher can judge: the hero is a `base-200` card over the page's own `base-100`, the pills carry theirs over the card's, and the first-run screen's own surfaces are the button and the note beneath it. `.card` rather than `.card.bg-base-200`, so the assertion reads the rendered colour rather than the class that requests it - with the class in the selector, an untinted card fails as "does not exist" instead of as the ratio of 1 it actually paints. `body` and anything carrying `bg-base-100` would composite to 1.0 in light and read as painting nothing.
RSpec.describe "The group home", type: :system do
  it "paints the hero and the lit pill in light, with no accessibility violations" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    create(:registration, event: next_event_for(member), member:, answer: :yes)
    sign_in_as member.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)

    expect(rendered_colour_scheme).to eq "light"
    expect(page).to paint ".card"
    expect(page).to paint "[id^=next_up] .btn[aria-current='true']"
    expect(page).to be_accessible
  end

  it "paints the hero and the lit pill in dark, with no accessibility violations" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    create(:registration, event: next_event_for(member), member:, answer: :yes)
    sign_in_as member.user
    prefer_colour_scheme :dark
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)

    expect(rendered_colour_scheme).to eq "dark"
    expect(page).to paint ".card"
    expect(page).to paint "[id^=next_up] .btn[aria-current='true']"
    expect(page).to be_accessible
  end

  # The first-run screen is the state a new group opens on, so it is the one a reader sees first and
  # the one worth proving paints. The note carries `bg-base-200` over the page's `base-100`, which
  # is what the matcher can judge here; the button is the call to action itself.
  it "paints the first-run screen, with no accessibility violations" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    sign_in_as member.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)

    expect(page).to have_text "Nothing in the diary"
    expect(page).to paint ".btn-primary"
    expect(page).to paint ".bg-base-200"
    expect(page).to be_accessible
  end

  it "lands on the event form when the first-run call to action is used" do
    member = create(:member, :owner, group: create(:group))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)
    click_link "New event"

    expect(page).to have_current_path new_group_event_path(member.group)
  end

  it "lands on the Members list when the first-run note's Invite the others is used" do
    member = create(:member, :owner, group: create(:group))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)
    click_link "Invite the others"

    expect(page).to have_current_path group_members_path(member.group)
  end

  # WHY: GHI-566 AC6. The Who's coming line is plain text under the name's stretched link, so a press on one of its tags lands on the event with nothing unfolded.
  it "lands on the event from a tag on the card's Who’s coming line" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    event = next_event_for(member)
    create(:registration, event:, member:, answer: :yes)
    sign_in_as member.user

    visit group_path(member.group)
    x, y = settled.find("[id^=next_up] [aria-label='yes']").evaluate_script("(box => [ box.left + box.width / 2, box.top + box.height / 2 ])(this.getBoundingClientRect())")
    page.driver.browser.mouse.click(x:, y:)

    expect(page).to have_current_path group_event_path(member.group, event)
  end

  # WHY: #473 AC1. The status line is a quiet fact, no control, so pressing it is pressing the card itself. Pressed by its coordinates, because Cuprite refuses to click an element something else covers, and being covered by the event's link is the point.
  it "lands on the event from a fact on the card" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    event = next_event_for(member)
    sign_in_as member.user

    visit group_path(member.group)
    x, y = settled.find("[id^=next_up] p", text: "Confirmed rehearsal").evaluate_script("(box => [ box.left + box.width / 2, box.top + box.height / 2 ])(this.getBoundingClientRect())")
    page.driver.browser.mouse.click(x:, y:)

    expect(page).to have_current_path group_event_path(member.group, event)
  end

  # WHY: GHI-566 AC2. The address line is plain text under the name's stretched link, so a press at its far end, past the place's name, is a press on the card.
  it "lands on the event from the far end of the card's address line" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    event = next_event_for(member)
    sign_in_as member.user
    resize_to [ 1280, 900 ]

    visit group_path(member.group)
    x, y = settled.find("[id^=next_up] p", text: "Community Hall").evaluate_script("(box => [ box.right - 4, box.top + box.height / 2 ])(this.getBoundingClientRect())")
    page.driver.browser.mouse.click(x:, y:)

    expect(page).to have_current_path group_event_path(member.group, event)
  end

  # WHY: #473 AC3, #487 AC1 and AC2. The name's link is stretched over the card, so each control is pressed to prove it still sits above that overlay; `have_current_path` waits for Turbo's navigation, where a bare `current_path` read races it.
  it "lands on Duplicate's form and on Edit's from the card's controls" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    event = next_event_for(member)
    sign_in_as member.user

    visit group_path(member.group)
    click_link "Duplicate Tuesday rehearsal"
    expect(page).to have_current_path duplicate_group_event_path(member.group, event)

    visit group_path(member.group)
    click_link "Edit Tuesday rehearsal"
    expect(page).to have_current_path edit_group_event_path(member.group, event)
  end

  # WHY: #461 AC1 and AC2. The gig card's name is stretched over it like the rehearsal card's, so pressing the link proves it sits above that overlay and lands on the list filtered to gigs rather than on the gig; what that list shows is `spec/requests/events_spec.rb`'s.
  it "lands on the events list filtered to gigs from the gig card's link" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    gig = next_gig_for(member)
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)
    expect(page).to be_accessible
    within(id: ActionView::RecordIdentifier.dom_id(gig, :next_up)) { click_link "All upcoming gigs" }

    expect(page).to have_current_path group_events_path(member.group, category: %w[ gig ])
  end

  # WHY: #461, the owner's pick of the footer row: a 44px row, the WCAG 2.5.5 target, under a hairline that paints, so the link reads as the card's own footer rather than the answer row's tail.
  it "draws the gig card's link as a 44px footer row under a divider" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    gig = next_gig_for(member)
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)

    expect(settled.find_by_id(ActionView::RecordIdentifier.dom_id(gig, :next_up)).find_link("All upcoming gigs").evaluate_script(<<~JS)).to eq [ 44, "1px", true ]
      ((box, style) => [ Math.round(box.height), style.borderTopWidth, style.borderTopStyle === "solid" && style.borderTopColor !== getComputedStyle(this.closest(".card")).backgroundColor ])(this.getBoundingClientRect(), getComputedStyle(this))
    JS
  end

  # WHY: #473 AC3. A press lands on whatever is topmost under it, so every control on the card has to be the topmost element at its own centre rather than the name's overlay.
  it "keeps every control on the card above the link to its event" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    event = next_event_for(member)
    create(:registration, event:, member:, answer: :yes)
    sign_in_as member.user
    resize_to [ 1280, 900 ]

    visit group_path(member.group)

    topmost = settled.find("[id^=next_up]").evaluate_script(<<~JS)
      [...this.querySelectorAll("a, button")].filter(control => !control.closest("h2")).map(control => (box => [ control.getAttribute("aria-label") || control.textContent.replace(/\\s+/g, " ").trim(), control.contains(document.elementFromPoint(box.left + box.width / 2, box.top + box.height / 2)) ])(control.getBoundingClientRect()))
    JS
    expect(topmost).to eq [ [ "Duplicate Tuesday rehearsal", true ], [ "Edit Tuesday rehearsal", true ], [ "Yes", true ], [ "Maybe", true ], [ "No", true ] ]
  end

  # The 12px the event screen keeps between Who’s coming? and its tags, and between the tags.
  it "spaces the card's Who’s coming? words and its tags 12px apart" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    create(:registration, event: next_event_for(member), member:, answer: :yes)
    sign_in_as member.user

    visit group_path(member.group)

    gaps = settled.find("[id^=next_up] p > span", exact_text: "Who’s coming?").evaluate_script(<<~JS)
      (label => { const items = [ label, ...[ "yes", "maybe" ].map(l => label.parentElement.querySelector(`[aria-label='${l}']`).parentElement) ]; return items.slice(1).map((el, i) => el.getBoundingClientRect().left - items[i].getBoundingClientRect().right) })(this)
    JS
    expect(gaps).to all(be_within(0.5).of(12))
  end

  # WHY: GHI-527 AC7. Two-digit counts are what stop the five tags fitting beside Who's coming? on a 320px phone.
  it "moves the card's Who’s coming tags under the words together on a narrow phone" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    event = next_event_for(member)
    %i[ yes no ].each { |answer| create_list(:member, 10, :active, group: member.group).each { create(:registration, event:, member: it, answer:) } }
    sign_in_as member.user
    resize_to [ 320, 640 ]

    visit group_path(member.group)

    tops = settled.find("[id^=next_up] p > span", exact_text: "Who’s coming?").evaluate_script(<<~JS)
      (label => [ label, ...label.parentElement.querySelectorAll("svg[role=img]") ].map(el => Math.round(el.getBoundingClientRect().top)))(this)
    JS
    expect([ tops.drop(1).uniq.size, tops[0] < tops[1] ]).to eq [ 1, true ]
  end

  # daisyUI grows every paragraph in a card body, so the question would stretch and push the buttons to the card's far edge.
  it "sets the card's answer buttons 16px after the question, as on the event screen" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    create(:registration, event: next_event_for(member), member:, answer: :yes)
    sign_in_as member.user
    resize_to [ 1280, 900 ]

    visit group_path(member.group)

    gap = settled.find("[id^=next_up] p", text: "Are you coming?").evaluate_script("(words => { words.selectNodeContents(this); return this.nextElementSibling.getBoundingClientRect().left - words.getBoundingClientRect().right })(document.createRange())")
    expect(gap).to be_within(0.5).of(16)
  end

  it "sets the card's answer 14px under Who’s coming?, its facts 8px apart" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    create(:registration, event: next_event_for(member), member:, answer: :yes)
    sign_in_as member.user

    visit group_path(member.group)

    gaps = settled.find("[id^=next_up] .card-body").evaluate_script(<<~JS)
      (rows => rows.slice(-3).map((row, i, last) => i && Math.round(row.getBoundingClientRect().top - last[i - 1].getBoundingClientRect().bottom)).slice(1))([ ...this.children ].filter(row => row.getClientRects().length))
    JS
    expect(gaps).to eq [ 8, 14 ]
  end

  it "sets the card's kicker as a secondary eyebrow" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    next_event_for(member)
    sign_in_as member.user

    visit group_path(member.group)

    kicker = find("[id^=next_up] .card-body > p:first-child").evaluate_script(<<~JS)
      ((style, probe) => [ style.color === getComputedStyle(probe).color, style.textTransform, style.fontWeight, style.letterSpacing, probe.remove() ].slice(0, 4))(getComputedStyle(this), document.body.appendChild(Object.assign(document.createElement("span"), { className: "text-secondary" })))
    JS
    expect(kicker).to eq [ true, "uppercase", "600", "0.6px" ]
  end

  # WHY: the owner's order on #470: an empty slot's line is set as the kicker it stands in for, in the muted ink rather than the secondary one, so it reads as the same eyebrow with nothing under it.
  it "sets an empty slot's line as a muted eyebrow" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    next_gig_for(member)
    sign_in_as member.user

    visit group_path(member.group)

    line = find("#no_rehearsal p").evaluate_script(<<~JS)
      ((style, probe) => [ style.color === getComputedStyle(probe).color, style.textTransform, style.fontWeight, style.letterSpacing, probe.remove() ].slice(0, 4))(getComputedStyle(this), document.body.appendChild(Object.assign(document.createElement("span"), { className: "text-base-content/70" })))
    JS
    expect(line).to eq [ true, "uppercase", "600", "0.6px" ]
  end

  it "shows the lit pill by its label in light" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    create(:registration, event: next_event_for(member), member:, answer: :yes)
    sign_in_as member.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)

    expect(rendered_colour_scheme).to eq "light"
    expect(label_contrast("[id^=next_up] .btn[aria-current='true']")).to be >= ContrastHelper::WCAG_AA
  end

  it "shows the same label in dark" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    create(:registration, event: next_event_for(member), member:, answer: :yes)
    sign_in_as member.user
    prefer_colour_scheme :dark
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)

    expect(rendered_colour_scheme).to eq "dark"
    expect(label_contrast("[id^=next_up] .btn[aria-current='true']")).to be >= ContrastHelper::WCAG_AA
  end

  # The card is drawn for a phone and the pills are a `join` of three, so whether the row of them
  # fits beside the tags is geometry: the markup is identical at both widths and no request spec
  # can tell the two apart.
  it "fits the card inside the page at both widths" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    create(:registration, event: next_event_for(member), member:, answer: :response_requested)
    sign_in_as member.user

    [ ViewportHelper::MOBILE, ViewportHelper::DESKTOP ].each do |viewport|
      resize_to viewport
      visit group_path(member.group)

      expect(overflowing?).to be false
    end
  end

  # WHY: #368; the card clamps a long event name at two lines, since it opens the event's screen, which draws the name whole; it wraps a long place name, and its Duplicate and Edit stay inside it.
  it "clamps a long one-word event name at two lines and wraps the place on a phone" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    event = create(:event, :rehearsal, group: member.group, creator: member, status: :confirmed, name: "SimpsoncalifragilisticexpialaciousannoyedgruntciousSimpsoncalifragilisticexpialaciousannoyedgruntcious", address: create(:address, name: "SimpsoncalifragilisticexpialaciousannoyedgruntciousSimpsoncalifragilisticexpialaciousannoyedgruntcious"), starts_at: 2.days.from_now.change(hour: 19), ends_at: 2.days.from_now.change(hour: 21))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)

    expect(clamped_lines("##{ActionView::RecordIdentifier.dom_id(event, :next_up)} h2 a")).to eq 2
    expect(gap_to_row_end("##{ActionView::RecordIdentifier.dom_id(event, :next_up)} [aria-label^='Edit']", "##{ActionView::RecordIdentifier.dom_id(event, :next_up)} .card-body")).to be >= 0
    expect(gap_to_row_end("##{ActionView::RecordIdentifier.dom_id(event, :next_up)} p > span.wrap-anywhere", "##{ActionView::RecordIdentifier.dom_id(event, :next_up)} .card-body")).to be >= 0
    expect(horizontal_overflow).to eq 0
  end

  it "clamps a long multi-word event name at two lines and wraps the place on a phone" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    event = create(:event, :rehearsal, group: member.group, creator: member, status: :confirmed, name: "The Extraordinarily Long Named Spring Concert Of The Riverside Community Choir Of Greater Springfield In The Valley", address: create(:address, name: "The Extraordinarily Long Named Community Hall Of Greater Springfield"), starts_at: 2.days.from_now.change(hour: 19), ends_at: 2.days.from_now.change(hour: 21))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)

    expect(clamped_lines("##{ActionView::RecordIdentifier.dom_id(event, :next_up)} h2 a")).to eq 2
    expect(gap_to_row_end("##{ActionView::RecordIdentifier.dom_id(event, :next_up)} [aria-label^='Edit']", "##{ActionView::RecordIdentifier.dom_id(event, :next_up)} .card-body")).to be >= 0
    expect(gap_to_row_end("##{ActionView::RecordIdentifier.dom_id(event, :next_up)} p > span.wrap-anywhere", "##{ActionView::RecordIdentifier.dom_id(event, :next_up)} .card-body")).to be >= 0
    expect(horizontal_overflow).to eq 0
  end

  # WHY: #522. Wrapped text takes the line's whole width, so without `flex-none` it squeezes the pin and starts left of the facts above it.
  it "starts a long place name in line with the facts above it, its pin on the name's first line" do
    member = create(:member, :active)
    event = create(:event, :rehearsal, group: member.group, creator: member, status: :confirmed, address: create(:address, name: "The Extraordinarily Long Named Community Hall Of Greater Springfield"), starts_at: 2.days.from_now.change(hour: 19), ends_at: 2.days.from_now.change(hour: 21))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_path(event.group)

    place = settled.find("##{ActionView::RecordIdentifier.dom_id(event, :next_up)} p > span.wrap-anywhere")
    expect(place.evaluate_script("(range => (range.selectNodeContents(this.parentElement.previousElementSibling.lastChild), this.getBoundingClientRect().left - range.getBoundingClientRect().left))(document.createRange())")).to be_within(0.5).of(0)
    expect(place.evaluate_script("(pin => pin.top + pin.height / 2 - this.getClientRects()[0].top - parseFloat(getComputedStyle(this).lineHeight) / 2)(this.previousElementSibling.getBoundingClientRect())")).to be_within(0.5).of(0)
  end

  # An answer keeps the reader where they pressed it: the card morphs in place, its question turned into the answer.
  # WHY: #473 AC3. Staying on the home is also what proves the press reached the answer button rather than the card's link to its event.
  it "writes the card's answer and stays on the home" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    event = next_event_for(member)
    registration = create(:registration, event:, member:, answer: :response_requested)
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)
    click_button "Yes"

    expect(page).to have_css "[id^=next_up] p", text: "Are you coming?"
    expect(page).to have_current_path group_path(member.group)
    expect(registration.reload).to be_yes
  end

  # WHY: GHI-563 AC2. The card's base-200 is the darker ground, where the translucent tint under an answer not chosen leaves its icon least room: a No on the dark card is the closest to 3:1. Each answer is pressed with Yes, Maybe and No chosen in turn.
  it "keeps every answer readable on the card's pressed face with Yes chosen, in light" do
    member = create(:member, :owner)
    event = next_event_for(member)
    create(:registration, event:, member:, answer: :yes)
    sign_in_as member.user
    prefer_colour_scheme :light

    visit group_path(member.group)

    expect(pressed_card_contrasts(event)).to all(satisfy { |_, (label, icon)| label >= ContrastHelper::WCAG_AA && icon >= ContrastHelper::WCAG_NON_TEXT })
  end

  # WHY: GHI-563 AC2.
  it "keeps every answer readable on the card's pressed face with Maybe chosen, in light" do
    member = create(:member, :owner)
    event = next_event_for(member)
    create(:registration, event:, member:, answer: :maybe)
    sign_in_as member.user
    prefer_colour_scheme :light

    visit group_path(member.group)

    expect(pressed_card_contrasts(event)).to all(satisfy { |_, (label, icon)| label >= ContrastHelper::WCAG_AA && icon >= ContrastHelper::WCAG_NON_TEXT })
  end

  # WHY: GHI-563 AC2.
  it "keeps every answer readable on the card's pressed face with No chosen, in light" do
    member = create(:member, :owner)
    event = next_event_for(member)
    create(:registration, event:, member:, answer: :no)
    sign_in_as member.user
    prefer_colour_scheme :light

    visit group_path(member.group)

    expect(pressed_card_contrasts(event)).to all(satisfy { |_, (label, icon)| label >= ContrastHelper::WCAG_AA && icon >= ContrastHelper::WCAG_NON_TEXT })
  end

  # WHY: GHI-563 AC2.
  it "keeps every answer readable on the card's pressed face with Yes chosen, in dark" do
    member = create(:member, :owner)
    event = next_event_for(member)
    create(:registration, event:, member:, answer: :yes)
    sign_in_as member.user
    prefer_colour_scheme :dark

    visit group_path(member.group)

    expect(pressed_card_contrasts(event)).to all(satisfy { |_, (label, icon)| label >= ContrastHelper::WCAG_AA && icon >= ContrastHelper::WCAG_NON_TEXT })
  end

  # WHY: GHI-563 AC2.
  it "keeps every answer readable on the card's pressed face with Maybe chosen, in dark" do
    member = create(:member, :owner)
    event = next_event_for(member)
    create(:registration, event:, member:, answer: :maybe)
    sign_in_as member.user
    prefer_colour_scheme :dark

    visit group_path(member.group)

    expect(pressed_card_contrasts(event)).to all(satisfy { |_, (label, icon)| label >= ContrastHelper::WCAG_AA && icon >= ContrastHelper::WCAG_NON_TEXT })
  end

  # WHY: GHI-563 AC2.
  it "keeps every answer readable on the card's pressed face with No chosen, in dark" do
    member = create(:member, :owner)
    event = next_event_for(member)
    create(:registration, event:, member:, answer: :no)
    sign_in_as member.user
    prefer_colour_scheme :dark

    visit group_path(member.group)

    expect(pressed_card_contrasts(event)).to all(satisfy { |_, (label, icon)| label >= ContrastHelper::WCAG_AA && icon >= ContrastHelper::WCAG_NON_TEXT })
  end

  it "draws the card's Duplicate and Edit at 20px, 20px apart" do
    member = create(:member, :owner)
    event = next_event_for(member)
    sign_in_as member.user

    visit group_path(member.group)

    expect(settled.find_by_id(ActionView::RecordIdentifier.dom_id(event, :next_up)).evaluate_script(<<~JS)).to eq [ 20, 20, 20 ]
      ((duplicate, edit) => [ duplicate.width, edit.width, Math.round(edit.left - duplicate.right) ])(...["Duplicate", "Edit"].map(verb => this.querySelector(`a[aria-label^='${verb} '] svg`).getBoundingClientRect()))
    JS
  end

  # WHY: #459 AC10. Which card leads is the request spec's; that each takes its own row is geometry, and only a browser lays it out. The gig starts first, so the rehearsal leading is the screen's order rather than the calendar's.
  it "stacks the rehearsal card above the gig card on a phone" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    rehearsal = next_event_for(member)
    gig = next_gig_for(member)
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)

    expect(card_box(rehearsal)["bottom"]).to be <= card_box(gig)["top"]
    expect(overflowing?).to be false
  end

  # WHY: #459 AC10, the desktop half: the column is wide enough for two cards side by side, and they still take a row each.
  it "stacks the rehearsal card above the gig card on a desktop too" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    rehearsal = next_event_for(member)
    gig = next_gig_for(member)
    sign_in_as member.user
    resize_to ViewportHelper::DESKTOP

    visit group_path(member.group)

    expect(card_box(rehearsal)["bottom"]).to be <= card_box(gig)["top"]
    expect(overflowing?).to be false
  end

  # WHY: #459 AC9. The empty slot is a surface of its own, `base-200` over the page, and its line is dimmed with a theme colour, so whether it paints and stays legible is the browser's to say.
  it "paints the empty rehearsal slot, with no accessibility violations" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    next_gig_for(member)
    sign_in_as member.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)

    expect(page).to have_text "NO REHEARSAL COMING UP"
    expect(page).to paint "#no_rehearsal"
    expect(page).to be_accessible
  end

  # WHY: the owner's rule for unconfirmed gigs ahead of no confirmed one: the empty gig slot gains the gig card's footer row, so whether the slot still paints, stays legible and draws that row at its 44px is the browser's to say.
  it "paints the empty gig slot with its footer row while unconfirmed gigs are ahead, with no accessibility violations" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    next_event_for(member)
    create(:event, :gig, group: member.group, creator: member, name: "Spring concert", status: :unconfirmed, starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours)
    sign_in_as member.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)

    expect([ page.has_text?("NO CONFIRMED GIG COMING UP"), settled.find_by_id("no_gig").find_link("All upcoming gigs (1)").evaluate_script("Math.round(this.getBoundingClientRect().height)") ]).to eq [ true, 44 ]
    expect(page).to paint "#no_gig"
    expect(page).to be_accessible
  end

  # WHY: GHI-556 AC1. That the reminder paints is what only a browser shows.
  it "paints the To do reminder, with no accessibility violations" do
    member = create(:member, :active, group: create(:group))
    create(:registration, member:, event: create(:event, :from_the_future, group: member.group, status: :confirmed), answer: :response_requested)
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)

    expect(page).to paint "#to_do_reminder"
    expect(page).to be_accessible
  end

  # WHY: GHI-556 AC7. The longest count the reminder draws still takes one line on a phone, which only a browser can lay out. Counted over a range of the link's text, since the link is a flex item and so a block, whose own client rects are one however many lines it wraps to.
  it "keeps the To do reminder on one line on a phone, even at 99+" do
    actor = create(:member, :active, :events_administrator, group: create(:group))
    create_list(:event, 100, :from_the_future, group: actor.group, creator: actor, status: :unconfirmed)
    sign_in_as actor.user
    resize_to ViewportHelper::MOBILE

    visit group_path(actor.group)

    expect(page).to have_link "You have 99+ events in To do."
    expect(measure("(() => { const range = document.createRange(); range.selectNodeContents(document.querySelector('#to_do_reminder a')); return range.getClientRects().length })()")).to eq 1
  end

  # WHY: GHI-556 AC2. That the reminder's link arrives on To do is what only a browser shows.
  it "leads the To do reminder to To do" do
    member = create(:member, :active, group: create(:group))
    create(:registration, member:, event: create(:event, :from_the_future, group: member.group, status: :confirmed), answer: :response_requested)
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)
    click_link "You have 1 event in To do."

    expect(page).to have_current_path group_events_path(member.group, scope: "to_do")
    expect(page).to be_accessible
  end

  # Whether the page scrolls sideways, which is the one overflow a reader on a phone notices first.
  def overflowing?
    measure("document.documentElement.scrollWidth > document.documentElement.clientWidth")
  end

  # The card states its own copy, so an event here has a fixed name, place and hour rather than the factory's random ones: a confirmed one, upcoming, so `Group#featured_event` answers it rather than whatever the factory rolled.
  def next_event_for(member)
    create(:event, :rehearsal,
      group: member.group,
      creator: member,
      name: "Tuesday rehearsal",
      status: :confirmed,
      address: create(:address, name: "Community Hall"),
      starts_at: 2.days.from_now.change(hour: 19),
      ends_at: 2.days.from_now.change(hour: 21))
  end

  # A confirmed gig the day before `next_event_for`'s rehearsal, with fixed copy for the same reason.
  def next_gig_for(member)
    create(:event, :gig,
      group: member.group,
      creator: member,
      name: "Winter concert",
      status: :confirmed,
      starts_at: 1.day.from_now.change(hour: 20),
      ends_at: 1.day.from_now.change(hour: 22))
  end

  # Each answer on an event's next-up card pressed in turn, by name, with its label's and its icon's contrast on the pressed face. The press is released off the button, so nothing is answered.
  def pressed_card_contrasts(event)
    %w[ Yes Maybe No ].each.with_index(1).to_h do |verb, place|
      button = "##{ActionView::RecordIdentifier.dom_id(event, :next_up)} form:nth-child(#{place}) > .answer-button"
      face_pressed(button)
      readings = [ label_contrast(button), glyph_contrast(button, ink: "svg") ]
      let_go_elsewhere
      [ verb, readings ]
    end
  end

  # The rendered box of an event's hero card, as the browser laid it out.
  def card_box(event)
    measure("document.getElementById('#{ActionView::RecordIdentifier.dom_id(event, :next_up)}').getBoundingClientRect().toJSON()")
  end
end
