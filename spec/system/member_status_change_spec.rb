require "rails_helper"

# Only what a browser adds: the add, edit and remove pages walked from the member's history, a refusal drawn on its field, and the confirm sheet a removal opens. Which changes are refused and what each write does to the history are `spec/models/member/status_change_spec.rb`'s and `spec/requests/members/status_changes_spec.rb`'s.
RSpec.describe "Changing a member's status history", type: :system do
  def member_since_60_days_ago(**) = travel_to(60.days.ago) { create(:member, :active, :with_all_attributes, **) }

  # A member active from 60 days ago, paused from 30 days ago and active again from 10 days ago.
  def three_periods(member)
    member.change_status(:paused, starts_on: 30.days.ago.to_date, updater: member)
    member.change_status(:active, starts_on: 10.days.ago.to_date, updater: member)
    member
  end

  # WHY: pausing the group's only active owner is refused, so their history is built while a co-owner holds the role, which is taken off afterwards.
  def sole_owner_with_three_periods
    owner    = member_since_60_days_ago(roles: [ build(:role, name: "owner") ])
    co_owner = create(:member, :active, group: owner.group, roles: [ build(:role, name: "owner") ])
    three_periods(owner)
    co_owner.roles.sole.destroy!
    owner
  end

  # WHY: GHI-477 AC3.
  it "opens the add page from the history's plus, its start date today" do
    actor  = create(:member, :active, :members_administrator, :with_all_attributes)
    target = member_since_60_days_ago(group: actor.group)
    sign_in_as actor.user

    visit group_member_path(target.group, target, tab: "status_history")
    click_link "Add status change"

    expect(page).to have_field "Start date", with: Date.current.iso8601
    expect(page).to be_accessible
  end

  # WHY: GHI-477 AC3.
  it "adds a change and lands back on the member with it listed" do
    actor  = create(:member, :active, :members_administrator, :with_all_attributes)
    target = member_since_60_days_ago(group: actor.group)
    sign_in_as actor.user

    visit new_group_member_status_change_path(target.group, target)
    find(".join input[type=radio][value='paused']").click
    fill_in "Start date", with: 20.days.ago.to_date.iso8601
    click_button "Save change"

    expect(page).to have_text "Status change was successfully added."
    expect(page).to have_css "#status_history table td", text: "paused"
  end

  # WHY: #586 AC2 and AC3, pressed in a browser: a members administrator moves an invitee to active before their Join, under the warning that the address is unproven.
  it "moves an invited member to active under the warning that their address is not verified" do
    actor   = create(:member, :active, :members_administrator, :with_all_attributes)
    invitee = create(:member, :invited, :with_all_attributes, group: actor.group)
    sign_in_as actor.user

    visit group_member_path(invitee.group, invitee, tab: "status_history")
    click_link "Add status change"
    expect(page).to paint(".alert-warning").and be_accessible
    find(".join input[type=radio][value='active']").click
    click_button "Save change"

    expect(page).to have_text "Status change was successfully added."
    expect(page).to have_css "#status_history table td", text: "active"
  end

  # WHY: #721 AC2, here and in the dark example below; the words' colour is what tells the kinds apart, since a soft alert of no kind still tints its background.
  it "sets the unverified address warning in the light theme's warning colour" do
    actor   = create(:member, :active, :members_administrator, :with_all_attributes)
    invitee = create(:member, :invited, :with_all_attributes, group: actor.group)
    sign_in_as actor.user
    prefer_colour_scheme :light

    visit new_group_member_status_change_path(invitee.group, invitee)

    expect(rendered_colour_scheme).to eq "light"
    expect(find(".alert", text: "has never signed in").evaluate_script("getComputedStyle(this).color")).to eq "rgb(103, 83, 1)"
  end

  it "sets the unverified address warning in the dark theme's warning colour" do
    actor   = create(:member, :active, :members_administrator, :with_all_attributes)
    invitee = create(:member, :invited, :with_all_attributes, group: actor.group)
    sign_in_as actor.user
    prefer_colour_scheme :dark

    visit new_group_member_status_change_path(invitee.group, invitee)

    expect(rendered_colour_scheme).to eq "dark"
    expect(find(".alert", text: "has never signed in").evaluate_script("getComputedStyle(this).color")).to eq "rgb(195, 169, 83)"
  end

  # WHY: GHI-477 AC11; the browser's own `min` and `max` hold the date to its bounds, so the refusal a browser can reach is the owner's.
  it "draws a refused edit's message on its field" do
    owner = sole_owner_with_three_periods
    sign_in_as owner.user

    visit edit_group_member_status_change_path(owner.group, owner, owner.status_changes.find_by!(starts_on: 10.days.ago.to_date))
    find(".join input[type=radio][value='inactive']").click
    click_button "Save change"

    expect(page).to have_css "#member_status_change_status_error", text: "cannot leave the group without an active owner"
    expect(page).to be_accessible
  end

  # WHY: GHI-477 AC6.
  it "removes a change through its confirm sheet, which names the periods that merge" do
    actor  = create(:member, :active, :members_administrator, :with_all_attributes)
    target = three_periods(member_since_60_days_ago(group: actor.group))
    sign_in_as actor.user

    visit edit_group_member_status_change_path(target.group, target, target.status_changes.find_by!(starts_on: 30.days.ago.to_date))
    open_sheet { click_button "Remove" }
    within("dialog[open]") do
      expect(page).to have_text "the active periods either side of it join into one"
      click_button "Remove"
    end

    expect(page).to have_text "Status change was successfully removed."
  end
end
