require "rails_helper"

# Only what a browser adds. Which controls the form draws for which reader and what a role box is
# described by are `spec/requests/members_spec.rb`'s assertions.
RSpec.describe "The member edit page", type: :system do
  context "when an owner edits a member's roles" do
    it "revokes every role once every box is unticked" do
      owner  = create(:member, :active, :owner, :with_all_attributes)
      member = create(:member, :active, group: owner.group, roles: [ build(:role, name: "administrator"), build(:role, name: "events_administrator") ])
      sign_in_as owner.user

      visit edit_group_member_path(member.group, member)
      uncheck "Administrator"
      uncheck "Events administrator"
      click_button "Save member"

      expect(page).to have_text "Member was successfully updated."
      expect(member.reload.roles).to be_empty
    end

    it "has no accessibility violations" do
      owner  = create(:member, :active, :owner, :with_all_attributes)
      member = create(:member, :active, :events_administrator, group: owner.group)
      sign_in_as owner.user

      visit edit_group_member_path(member.group, member)

      expect(page).to have_checked_field "Events administrator"
      expect(page).to paint "[data-dialog-target='trigger'].btn-error"
      expect(page).to be_accessible
    end

    # Which names a role implies is `spec/models/role_spec.rb`'s; that ticking a box greys the rows
    # those names belong to, and that the grey lifts again, only happens in a browser.
    it "greys the narrower roles while owner is ticked, and lifts the grey once it is not" do
      owner  = create(:member, :active, :owner, :with_all_attributes)
      member = create(:member, :active, group: owner.group)
      sign_in_as owner.user

      visit edit_group_member_path(member.group, member)
      check "Owner"

      colour_of = ->(selector) { page.evaluate_script "getComputedStyle(document.querySelector(arguments[0])).color", selector }

      expect(page).to have_css "[data-implied]", count: 3
      expect(colour_of["[data-implied] label"]).not_to eq colour_of["[data-role-implications-target=role]:not([data-implied]) label"]

      uncheck "Owner"

      expect(page).to have_no_css "[data-implied]"
    end

    # A greyed box is presentation alone, so what it shows is what the form posts.
    it "keeps a greyed role the member already holds when the save is about something else" do
      owner  = create(:member, :active, :owner, :with_all_attributes)
      member = create(:member, :active, group: owner.group, roles: [ build(:role, name: "administrator"), build(:role, name: "events_administrator") ])
      sign_in_as owner.user

      visit edit_group_member_path(member.group, member)
      expect(page).to have_css "[data-implied]", count: 2
      click_button "Save member"

      expect(page).to have_text "Member was successfully updated."
      expect(member.reload.roles.map(&:name)).to contain_exactly "administrator", "events_administrator"
    end

    # axe-core measures the grey here: it is a colour with its own alpha, which
    # `ContrastHelper#text_contrast` reads as the opaque colour.
    it "keeps a greyed role readable in light" do
      owner  = create(:member, :active, :owner, :with_all_attributes)
      member = create(:member, :active, :administrator, group: owner.group)
      sign_in_as owner.user
      prefer_colour_scheme :light

      visit edit_group_member_path(member.group, member)

      expect(rendered_colour_scheme).to eq "light"
      expect(page).to have_css "[data-implied]", count: 2
      expect(page).to be_accessible
    end

    it "keeps a greyed role readable in dark" do
      owner  = create(:member, :active, :owner, :with_all_attributes)
      member = create(:member, :active, :administrator, group: owner.group)
      sign_in_as owner.user
      prefer_colour_scheme :dark

      visit edit_group_member_path(member.group, member)

      expect(rendered_colour_scheme).to eq "dark"
      expect(page).to have_css "[data-implied]", count: 2
      expect(page).to be_accessible
    end
  end

  # WHY: GHI-477; the page of a member whose roles this column may not grant holds the name and the removal alone, a layout no form shares.
  it "draws the name and Remove alone for a members administrator, with no accessibility violations" do
    actor  = create(:member, :active, :members_administrator, :with_all_attributes)
    target = create(:member, :with_all_attributes, group: actor.group)
    sign_in_as actor.user

    visit edit_group_member_path(actor.group, target)

    expect(page).to have_button "Remove"
    expect(page).to have_no_button "Save member"
    expect(page).to be_accessible
  end

  it "removes the member through the confirm sheet and lands on the roster" do
    actor  = create(:member, :active, :members_administrator, :with_all_attributes)
    target = create(:member, :with_all_attributes, group: actor.group)
    sign_in_as actor.user

    visit edit_group_member_path(actor.group, target)
    open_sheet { click_button "Remove" }
    within("dialog[open]") { click_button "Remove" }

    expect(page).to have_current_path group_members_path(actor.group)
    expect(page).to have_text "Member was successfully destroyed."
    expect(Member.exists?(target.id)).to be false
  end

  # "Remove | Cancel | Save member" fits the 508px row a 540px window leaves, which Edit profile's wider row does not. Three equal shares of 508px less two 8px gaps. The owner's, since only their page holds a form.
  it "shares one line equally between its three buttons where they fit" do
    actor  = create(:member, :active, :owner, :with_all_attributes)
    target = create(:member, :with_all_attributes, group: actor.group)
    sign_in_as actor.user
    resize_to [ 540, 900 ]

    visit edit_group_member_path(actor.group, target)

    expect(page).to have_button "Remove"
    expect(form_actions_layout).to eq({ "buttons" => [ [ "Remove", 164 ], [ "Cancel", 164 ], [ "Save member", 164 ] ], "lines" => 1 })
  end

  # WHY: #368; the heading names the member, so it wraps a long name inside the screen.
  it "wraps a long one-word name in its heading on a phone" do
    owner = create(:member, :active, :owner)
    member = create(:member, :active, group: owner.group, user: create(:user, first_name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious", last_name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious"))
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit edit_group_member_path(owner.group, member)

    expect(page).to have_button "Save member"
    expect(horizontal_overflow).to eq 0
  end

  it "wraps a long multi-word name in its heading on a phone" do
    owner = create(:member, :active, :owner)
    member = create(:member, :active, group: owner.group, user: create(:user, first_name: "Maximilian Bartholomew Featherstonehaugh", last_name: "Montgomery Worthington Smythe"))
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit edit_group_member_path(owner.group, member)

    expect(page).to have_button "Save member"
    expect(horizontal_overflow).to eq 0
  end
end
