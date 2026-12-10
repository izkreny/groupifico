require "rails_helper"

# Only what a browser adds. Who is offered the form and what a role box is described by are
# `spec/requests/members/roles_spec.rb`'s assertions.
RSpec.describe "The member roles page", type: :system do
  context "when an owner edits a member's roles" do
    it "revokes every role once every box is unticked" do
      owner  = create(:member, :active, :owner, :with_all_attributes)
      member = create(:member, :active, group: owner.group, roles: [ build(:role, name: "administrator"), build(:role, name: "events_administrator") ])
      sign_in_as owner.user

      visit edit_group_member_roles_path(member.group, member)
      uncheck "Administrator"
      uncheck "Events administrator"
      click_button "Save roles"

      expect(page).to have_text "Roles were successfully updated."
      expect(member.reload.roles).to be_empty
    end

    it "has no accessibility violations" do
      owner  = create(:member, :active, :owner, :with_all_attributes)
      member = create(:member, :active, :events_administrator, group: owner.group)
      sign_in_as owner.user

      visit edit_group_member_roles_path(member.group, member)

      expect(page).to have_checked_field "Events administrator"
      expect(page).to be_accessible
    end

    # Which names a role implies is `spec/models/role_spec.rb`'s; that ticking a box greys the rows
    # those names belong to, and that the grey lifts again, only happens in a browser.
    it "greys the narrower roles while owner is ticked, and lifts the grey once it is not" do
      owner  = create(:member, :active, :owner, :with_all_attributes)
      member = create(:member, :active, group: owner.group)
      sign_in_as owner.user

      visit edit_group_member_roles_path(member.group, member)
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

      visit edit_group_member_roles_path(member.group, member)
      expect(page).to have_css "[data-implied]", count: 2
      click_button "Save roles"

      expect(page).to have_text "Roles were successfully updated."
      expect(member.reload.roles.map(&:name)).to contain_exactly "administrator", "events_administrator"
    end

    # axe-core measures the grey here: it is a colour with its own alpha, which
    # `ContrastHelper#text_contrast` reads as the opaque colour.
    it "keeps a greyed role readable in light" do
      owner  = create(:member, :active, :owner, :with_all_attributes)
      member = create(:member, :active, :administrator, group: owner.group)
      sign_in_as owner.user
      prefer_colour_scheme :light

      visit edit_group_member_roles_path(member.group, member)

      expect(rendered_colour_scheme).to eq "light"
      expect(page).to have_css "[data-implied]", count: 2
      expect(page).to be_accessible
    end

    it "keeps a greyed role readable in dark" do
      owner  = create(:member, :active, :owner, :with_all_attributes)
      member = create(:member, :active, :administrator, group: owner.group)
      sign_in_as owner.user
      prefer_colour_scheme :dark

      visit edit_group_member_roles_path(member.group, member)

      expect(rendered_colour_scheme).to eq "dark"
      expect(page).to have_css "[data-implied]", count: 2
      expect(page).to be_accessible
    end
  end

  # WHY: #368; the heading names the member, so it wraps a long name inside the screen.
  it "wraps a long one-word name in its heading on a phone" do
    owner = create(:member, :active, :owner)
    member = create(:member, :active, group: owner.group, user: create(:user, first_name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious", last_name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious"))
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit edit_group_member_roles_path(owner.group, member)

    expect(page).to have_button "Save roles"
    expect(horizontal_overflow).to eq 0
  end

  it "wraps a long multi-word name in its heading on a phone" do
    owner = create(:member, :active, :owner)
    member = create(:member, :active, group: owner.group, user: create(:user, first_name: "Maximilian Bartholomew Featherstonehaugh", last_name: "Montgomery Worthington Smythe"))
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit edit_group_member_roles_path(owner.group, member)

    expect(page).to have_button "Save roles"
    expect(horizontal_overflow).to eq 0
  end
end
