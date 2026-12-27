require "rails_helper"

# One file for the two screens, because they render one `groups/_form` and the branches that
# separate them are the subject.
#
# Only what a browser adds. Which segments the control offers, what it preselects, whether the
# type is text or a control, which of the address's two shapes is drawn and who sees the delete
# are all `spec/requests/groups_spec.rb`'s assertions, and per the duplication rule in
# `.agents/testing.md` none of them comes back here. What is left is the part no request spec can
# see: that a `.join` of radios painted as buttons rather than as bare dots, that choosing a
# segment actually changes the answer the form will submit, that the pencil and the delete are
# controls a person can use and land where they say, and that a refused save comes back with what
# was typed still in the fields.
RSpec.describe "The group form", type: :system do
  # `.btn` on a radio is the whole claim: the class is in the markup either way, and only the
  # browser knows whether daisyUI drew a button face or left three 16px dots. Both dimensions,
  # because a `join-item` that lost its `btn` still has the input's own width.
  it "paints the type as a row of buttons rather than as bare radios" do
    sign_in_as create(:user)

    visit new_group_path
    box = measure(<<~JAVASCRIPT)
      (() => {
        const r = document.querySelector(".join input[type=radio]").getBoundingClientRect();
        return [ Math.round(r.width), Math.round(r.height) ];
      })()
    JAVASCRIPT

    expect(box.first).to be > 40
    expect(box.last).to be > 24
  end

  it "paints the new group screen in light, with no accessibility violations" do
    sign_in_as create(:user)
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit new_group_path

    expect(rendered_colour_scheme).to eq "light"
    expect(page).to paint ".join input[type=radio]:checked"
    expect(page).to be_accessible
  end

  it "paints the new group screen in dark, with no accessibility violations" do
    sign_in_as create(:user)
    prefer_colour_scheme :dark
    resize_to ViewportHelper::MOBILE

    visit new_group_path

    expect(rendered_colour_scheme).to eq "dark"
    expect(page).to paint ".join input[type=radio]:checked"
    expect(page).to be_accessible
  end

  # The control is three inputs sharing one name, so "only one answer survives" is a browser fact
  # rather than a markup one. Asserting the submitted record is what makes it about the form.
  it "sends the segment the reader chose rather than the one it opened on" do
    sign_in_as create(:user)

    visit new_group_path
    fill_in "group_name", with: "Riverside Choir"
    find(".join input[type=radio][value='band']").click
    click_button "Create group"

    expect(page).to have_current_path group_path(Group.sole)
    expect(Group.sole.group_type).to eq "band"
  end

  it "keeps every typed value when the save is refused" do
    sign_in_as create(:user)

    visit new_group_path
    find(".join input[type=radio][value='choir']").click
    fill_in "group_description", with: "Tuesdays at the hall."
    fill_in "group_address_attributes_city", with: "Springfield"
    click_button "Create group"

    expect(page).to have_css "#group_name_error"
    expect(page).to have_field "group_description", with: "Tuesdays at the hall."
    expect(page).to have_field "group_address_attributes_city", with: "Springfield"
    expect(page).to have_css ".join input[type=radio][value='choir']:checked", visible: :all
  end

  # The failure `spec/support/viewport_helper.rb` records from #245, which this screen reproduced:
  # daisyUI's `.label` is `white-space: nowrap`, so the hint's box stays inside the column while
  # its text runs off the screen. Every box measurement reports the page as clean and only the
  # document's own scroll width knows, which is what `horizontal_overflow` reads.
  it "keeps the type hint inside a phone's width" do
    sign_in_as create(:user)
    resize_to ViewportHelper::MOBILE

    visit new_group_path

    expect(page).to have_css "#group_group_type_hint"
    expect(horizontal_overflow).to eq 0
  end

  it "returns to the groups index when the new group screen is cancelled" do
    sign_in_as create(:user)

    visit new_group_path
    click_link "Cancel"

    expect(page).to have_current_path groups_path
  end

  # "Cancel | Create group" fits a phone's 358px row: half of it each, less the 8px gap.
  it "shares one line equally between the new group screen's two buttons on a phone" do
    sign_in_as create(:user)
    resize_to ViewportHelper::MOBILE

    visit new_group_path

    expect(page).to have_button "Create group"
    expect(form_actions_layout).to eq({ "buttons" => [ [ "Cancel", 175 ], [ "Create group", 175 ] ], "lines" => 1 })
  end

  context "when the group already exists" do
    # "Delete group | Cancel | Save changes" fits the 508px row a 540px window leaves, which Edit profile's wider row does not. Three equal shares of 508px less two 8px gaps.
    it "shares one line equally between its three buttons where they fit" do
      member = create(:member, :active, :owner, :with_all_attributes)
      sign_in_as member.user
      resize_to [ 540, 900 ]

      visit edit_group_path(member.group)

      expect(page).to have_button "Delete group"
      expect(form_actions_layout).to eq({ "buttons" => [ [ "Delete group", 164 ], [ "Cancel", 164 ], [ "Save changes", 164 ] ], "lines" => 1 })
    end

    it "paints it in light, with no accessibility violations" do
      member = create(:member, :active, :owner, :with_all_attributes)
      sign_in_as member.user
      prefer_colour_scheme :light
      resize_to ViewportHelper::MOBILE

      visit edit_group_path(member.group)

      expect(rendered_colour_scheme).to eq "light"
      expect(page).to paint ".card"
      expect(page).to be_accessible
    end

    it "paints it in dark, with no accessibility violations" do
      member = create(:member, :active, :owner, :with_all_attributes)
      sign_in_as member.user
      prefer_colour_scheme :dark
      resize_to ViewportHelper::MOBILE

      visit edit_group_path(member.group)

      expect(rendered_colour_scheme).to eq "dark"
      expect(page).to paint ".card"
      expect(page).to be_accessible
    end

    # WHY: #368; the card wraps a long saved place name and its street whole and keeps the pencil inside it.
    it "wraps a long one-word place name and street inside its card on a phone" do
      address = create(:address, name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious", street_name: "SimpsoncalifragilisticexpialaciousannoyedgruntciousSimpsoncalifragilisticexpialaciousannoyedgruntcious", city: "Springfield")
      member = create(:member, :active, :owner, group: create(:group, address:))
      sign_in_as member.user
      resize_to ViewportHelper::MOBILE

      visit edit_group_path(member.group)

      expect(gap_to_row_end("a[aria-label='Correct address']", "main .card-body")).to be >= 0
      expect(horizontal_overflow).to eq 0
    end

    it "wraps a long multi-word place name and street inside its card on a phone" do
      address = create(:address, name: "The Extraordinarily Long Named Community Hall Of Greater Springfield", street_name: "The Extraordinarily Long Named Avenue Of The Riverside Community", city: "Springfield")
      member = create(:member, :active, :owner, group: create(:group, address:))
      sign_in_as member.user
      resize_to ViewportHelper::MOBILE

      visit edit_group_path(member.group)

      expect(gap_to_row_end("a[aria-label='Correct address']", "main .card-body")).to be >= 0
      expect(horizontal_overflow).to eq 0
    end

    # WHY: #368; the screen's heading names the group, so it wraps a long name inside the screen.
    it "wraps a long one-word group name in its heading on a phone" do
      member = create(:member, :active, :owner, group: create(:group, name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious"))
      sign_in_as member.user
      resize_to ViewportHelper::MOBILE

      visit edit_group_path(member.group)

      expect(page).to have_button "Delete group"
      expect(horizontal_overflow).to eq 0
    end

    it "wraps a long multi-word group name in its heading on a phone" do
      member = create(:member, :active, :owner, group: create(:group, name: "The Extraordinarily Long Named Riverside Community Choir Of Greater Springfield"))
      sign_in_as member.user
      resize_to ViewportHelper::MOBILE

      visit edit_group_path(member.group)

      expect(page).to have_button "Delete group"
      expect(horizontal_overflow).to eq 0
    end

    it "lands on the address's own form when the pencil is used" do
      member = create(:member, :active, :owner, :with_all_attributes)
      sign_in_as member.user

      visit edit_group_path(member.group)
      find("a[aria-label='Correct address']").click

      expect(page).to have_current_path edit_address_path(member.group.address, return_to: edit_group_path(member.group))
    end

    # WHY: GHI-564 AC1.
    it "lands back here when the address's correction is cancelled" do
      member = create(:member, :active, :owner, :with_all_attributes)
      sign_in_as member.user

      visit edit_group_path(member.group)
      find("a[aria-label='Correct address']").click
      click_link "Cancel"

      expect(page).to have_current_path edit_group_path(member.group)
    end

    # WHY: GHI-564 AC1. A refused save draws the form again at a URL without the query string, so only what the form itself submitted says where it was opened from.
    it "lands back here when the address's correction is cancelled after a refused save" do
      member = create(:member, :active, :owner, :with_all_attributes)
      sign_in_as member.user

      visit edit_group_path(member.group)
      find("a[aria-label='Correct address']").click
      fill_in "address_name", with: ""
      click_button "Save"
      expect(page).to have_css "#address_name_error"
      click_link "Cancel"

      expect(page).to have_current_path edit_group_path(member.group)
    end

    it "draws the address's pencil at 20px, as every icon control" do
      member = create(:member, :active, :owner, :with_all_attributes)
      sign_in_as member.user

      visit edit_group_path(member.group)

      expect(width_of("a[aria-label='Correct address'] svg")).to eq 20
    end

    it "returns to the group home when the edit screen is cancelled" do
      member = create(:member, :active, :owner)
      sign_in_as member.user

      visit edit_group_path(member.group)
      click_link "Cancel"

      expect(page).to have_current_path group_path(member.group)
    end
  end
end
