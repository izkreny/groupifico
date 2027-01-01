require "rails_helper"

# Frame 9k's screen: whether it paints and where its links land. What it draws for which reader is
# `spec/requests/addresses_spec.rb`'s, and Cancel and Save back onto it belong to the correction
# form's own file, `spec/system/address_edit_page_spec.rb`.
RSpec.describe "The place screen", type: :system do
  # `:with_all_attributes` reaches the address through the traits that already name it: member's
  # associates `group, :with_all_attributes` and group's associates `address, :with_all_attributes`.
  let(:member) { create(:member, :owner, :with_all_attributes) }

  it "draws the pencil at 20px in enough contrast, with no accessibility violations" do
    sign_in_as member.user

    visit address_path(member.group.address)

    expect(width_of("a[aria-label='Correct address'] svg")).to eq 20
    expect(glyph_contrast("a[aria-label='Correct address']")).to be >= ContrastHelper::WCAG_NON_TEXT
    expect(page).to be_accessible
  end

  it "draws the pencil at 20px in enough contrast in dark, with no accessibility violations" do
    sign_in_as member.user
    prefer_colour_scheme :dark
    resize_to ViewportHelper::MOBILE

    visit address_path(member.group.address)

    expect(rendered_colour_scheme).to eq "dark"
    expect(width_of("a[aria-label='Correct address'] svg")).to eq 20
    expect(glyph_contrast("a[aria-label='Correct address']")).to be >= ContrastHelper::WCAG_NON_TEXT
    expect(page).to be_accessible
  end

  # WHY: GHI-567 AC1, AC3; the suite's browser cannot hover, as a phone cannot, so the map link's mark has to show at rest.
  it "underlines the street's map link where nothing hovers, in light, with no accessibility violations" do
    sign_in_as member.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit address_path(member.group.address)

    expect(rendered_colour_scheme).to eq "light"
    expect(page.evaluate_script("[...document.querySelectorAll('#address_#{member.group.address.id} a.link')].map((a) => getComputedStyle(a).textDecorationLine)")).to eq %w[ underline ]
    expect(page).to be_accessible
  end

  # WHY: GHI-567 AC1, AC3.
  it "underlines the street's map link where nothing hovers, in dark, with no accessibility violations" do
    sign_in_as member.user
    prefer_colour_scheme :dark
    resize_to ViewportHelper::MOBILE

    visit address_path(member.group.address)

    expect(rendered_colour_scheme).to eq "dark"
    expect(page.evaluate_script("[...document.querySelectorAll('#address_#{member.group.address.id} a.link')].map((a) => getComputedStyle(a).textDecorationLine)")).to eq %w[ underline ]
    expect(page).to be_accessible
  end

  # WHY: GHI-567 AC1, AC3; a place with neither street nor area makes its name the map link.
  it "underlines the name's map link where nothing hovers, with no accessibility violations" do
    owner = create(:member, :owner, group: create(:group, address: create(:address)))
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit address_path(owner.group.address)

    expect(page.evaluate_script("[...document.querySelectorAll('#address_#{owner.group.address.id} h2 a.link')].map((a) => getComputedStyle(a).textDecorationLine)")).to eq %w[ underline ]
    expect(page).to be_accessible
  end

  # WHY: #368; the screen wraps a long place name, street, area and home group's name, and keeps the pencil and the map link inside it; a Used by event name trims, since it links to the event's screen, which draws it whole.
  it "wraps a long one-word place, street, area and group and trims a Used by event on a phone" do
    address = create(:address, name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious", street_name: "SimpsoncalifragilisticexpialaciousannoyedgruntciousSimpsoncalifragilisticexpialaciousannoyedgruntcious", city: "SimpsoncalifragilisticexpialaciousannoyedgruntciousSimpsoncalifragilisticexpialaciousannoyedgruntcious")
    owner = create(:member, :active, :owner, group: create(:group, name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious", address:))
    create(:event, group: owner.group, creator: owner, address:, name: "SimpsoncalifragilisticexpialaciousannoyedgruntciousSimpsoncalifragilisticexpialaciousannoyedgruntcious")
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit address_path(address)

    expect(gap_to_row_end("#address_#{address.id} a.btn", "#address_#{address.id}")).to be >= 0
    expect(gap_to_row_end("#address_#{address.id} address a", "#address_#{address.id}")).to be >= 0
    expect(truncated?("section[aria-labelledby='used_by'] li a")).to be true
    expect(horizontal_overflow).to eq 0
  end

  it "wraps a long multi-word place, street, area and group and trims a Used by event on a phone" do
    address = create(:address, name: "The Extraordinarily Long Named Community Hall Of Greater Springfield", street_name: "The Extraordinarily Long Named Avenue Of The Riverside Community", city: "The Extraordinarily Long Named City Of Greater Springfield In The Valley")
    owner = create(:member, :active, :owner, group: create(:group, name: "The Extraordinarily Long Named Riverside Community Choir Of Greater Springfield", address:))
    create(:event, group: owner.group, creator: owner, address:, name: "The Extraordinarily Long Named Spring Concert Of The Riverside Community Choir")
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit address_path(address)

    expect(gap_to_row_end("#address_#{address.id} a.btn", "#address_#{address.id}")).to be >= 0
    expect(gap_to_row_end("#address_#{address.id} address a", "#address_#{address.id}")).to be >= 0
    expect(truncated?("section[aria-labelledby='used_by'] li a")).to be true
    expect(horizontal_overflow).to eq 0
  end

  it "lands on the correction form from the pencil" do
    sign_in_as member.user

    visit address_path(member.group.address)
    click_link "Correct address"

    expect(page).to have_current_path edit_address_path(member.group.address)
  end

  # WHY: GHI-564 AC2.
  it "lands on the group's home from the back chevron" do
    sign_in_as member.user

    visit address_path(member.group.address)
    click_link "Back"

    expect(page).to have_current_path group_path(member.group)
  end

  it "lands on an event from Used by" do
    event = create(:event, group: member.group, address: member.group.address, name: "Tuesday rehearsal")
    sign_in_as member.user

    visit address_path(member.group.address)
    click_link "Tuesday rehearsal"

    expect(page).to have_current_path group_event_path(member.group, event)
  end

  # WHY: GHI-576 AC1. The date is no control, so pressing it is pressing the row. Pressed by its coordinates, because Cuprite refuses to click an element something else covers, and being covered by the name's link is the point.
  it "lands on an event from its Used by row's date on a phone" do
    event = create(:event, group: member.group, address: member.group.address, name: "Tuesday rehearsal")
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit address_path(member.group.address)
    x, y = settled.find("section[aria-labelledby='used_by'] li .text-xs").evaluate_script("(box => [ box.left + box.width / 2, box.top + box.height / 2 ])(this.getBoundingClientRect())")
    page.driver.browser.mouse.click(x:, y:)

    expect(page).to have_current_path group_event_path(member.group, event)
  end

  # WHY: GHI-576 AC1. The row's right column holds nothing, so the press lands on the row itself rather than on its name or date.
  it "lands on an event from its Used by row's empty end on a desktop" do
    event = create(:event, group: member.group, address: member.group.address, name: "Tuesday rehearsal")
    sign_in_as member.user
    resize_to [ 1280, 800 ]

    visit address_path(member.group.address)
    x, y = settled.find("section[aria-labelledby='used_by'] li").evaluate_script("(box => [ box.right - 8, box.top + box.height / 2 ])(this.getBoundingClientRect())")
    page.driver.browser.mouse.click(x:, y:)

    expect(page).to have_current_path group_event_path(member.group, event)
  end

  # WHY: GHI-576 AC4; the place screen with an event in Used by, whose row the name's link now covers.
  it "draws Used by in light with no accessibility violations" do
    create(:event, group: member.group, address: member.group.address, name: "Tuesday rehearsal")
    sign_in_as member.user
    prefer_colour_scheme :light

    visit address_path(member.group.address)

    expect(rendered_colour_scheme).to eq "light"
    expect(page).to have_css("section[aria-labelledby='used_by'] li a").and be_accessible
  end

  # WHY: GHI-576 AC4.
  it "draws Used by in dark with no accessibility violations" do
    create(:event, group: member.group, address: member.group.address, name: "Tuesday rehearsal")
    sign_in_as member.user
    prefer_colour_scheme :dark

    visit address_path(member.group.address)

    expect(rendered_colour_scheme).to eq "dark"
    expect(page).to have_css("section[aria-labelledby='used_by'] li a").and be_accessible
  end
end
