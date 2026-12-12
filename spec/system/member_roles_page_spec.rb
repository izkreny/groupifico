require "rails_helper"

# Only what a browser adds to the roles edit page. Who may open it and what its form draws are
# `spec/requests/members/roles_spec.rb`'s assertions. What is left: that the switches paint and the
# page has no accessibility violations, how its table lines up, and what the switches, their locks
# and the save do once pressed.
RSpec.describe "The member roles page", type: :system do
  # WHY: GHI-547 AC4.
  it "paints the roles form's switches in light on a phone, with no accessibility violations" do
    owner  = create(:member, :active, :owner, :with_all_attributes)
    target = create(:member, :active, :events_administrator, :with_all_attributes, group: owner.group)
    sign_in_as owner.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit edit_group_member_roles_path(target.group, target)

    expect(rendered_colour_scheme).to eq "light"
    expect(role_switch_colour("events_administrator")).to eq [ true, true ]
    expect(page).to have_checked_field("Events administrator").and be_accessible
  end

  # WHY: GHI-547 AC4.
  it "paints the roles form's switches in dark on a desktop, with no accessibility violations" do
    owner  = create(:member, :active, :owner, :with_all_attributes)
    target = create(:member, :active, :events_administrator, :with_all_attributes, group: owner.group)
    sign_in_as owner.user
    prefer_colour_scheme :dark
    resize_to ViewportHelper::DESKTOP

    visit edit_group_member_roles_path(target.group, target)

    expect(rendered_colour_scheme).to eq "dark"
    expect(role_switch_colour("events_administrator")).to eq [ true, true ]
    expect(page).to have_checked_field("Events administrator").and be_accessible
  end

  # WHY: GHI-547 AC9, the roles form drawn as the Roles tab's table, a column more for the switches.
  it "draws the roles form as the Roles tab's table on a desktop, a column more for the switches" do
    owner  = create(:member, :active, :owner, :with_all_attributes)
    sign_in_as owner.user
    resize_to ViewportHelper::DESKTOP

    visit edit_group_member_roles_path(owner.group, owner)

    expect(roles_layout("main form table")).to eq({ "head" => [ "ROLE", "DESCRIPTION", "Held" ], "columns" => 3, "lines" => [ "1px", "1px", "1px", "1px" ] })
  end

  # WHY: GHI-547 N4. A table shares its width by what its cells hold, so without a set Role width the descriptions start somewhere else on every screen; the Role column is 12rem on both, wide enough for "Members administrator" on one line.
  it "starts the descriptions in the same place on the Roles tab and on the roles form, on a desktop" do
    owner  = create(:member, :active, :owner, :with_all_attributes)
    target = create(:member, :active, :events_administrator, :with_all_attributes, group: owner.group)
    sign_in_as owner.user
    resize_to ViewportHelper::DESKTOP

    visit group_member_path(target.group, target)
    on_tab = description_start("#roles table")
    visit edit_group_member_roles_path(target.group, target)

    expect([ on_tab, description_start("main form table"), page.evaluate_script("document.querySelector('label[for=member_roles_members_administrator]').getClientRects().length") ]).to eq [ 192, 192, 1 ]
  end

  # WHY: GHI-547 AC5, pressed in a browser: the switches post what they show, and the save lands back on the member's Roles tab.
  it "revokes every role once every switch is off and Save changes is pressed" do
    owner  = create(:member, :active, :owner, :with_all_attributes)
    target = create(:member, :active, group: owner.group, roles: [ build(:role, name: "events_administrator"), build(:role, name: "members_administrator") ])
    sign_in_as owner.user

    visit edit_group_member_roles_path(target.group, target)
    uncheck "Events administrator"
    uncheck "Members administrator"
    click_button "Save changes"

    expect(page).to have_current_path group_member_path(target.group, target)
    expect(page).to have_text("Roles were successfully updated.").and have_css("main nav.tabs a[aria-current=page]", text: "Roles (0)")
    expect(target.reload.roles).to be_empty
  end

  # WHY: #586 AC1 and AC3, pressed in a browser: the owner sets an invitee's roles before their Join, under the warning that the address is unproven.
  it "saves an invited member's roles under the warning that their address is not verified" do
    owner   = create(:member, :active, :owner, :with_all_attributes)
    invitee = create(:member, :invited, :with_all_attributes, group: owner.group)
    sign_in_as owner.user

    visit group_member_path(invitee.group, invitee)
    click_link "Edit roles"
    expect(page).to paint(".alert-warning").and be_accessible
    check "Owner"
    click_button "Save changes"

    expect(page).to have_text("Roles were successfully updated.").and have_css("main nav.tabs a[aria-current=page]", text: "Roles (1)")
  end

  # WHY: GHI-547 N3. A locked switch shows on and says what includes it, so it is never offered as a change it cannot make; switching the broader role off hands each switch back the member's own state.
  it "locks the roles Owner includes, on and named, and hands each back its own state once Owner is off" do
    owner  = create(:member, :active, :owner, :with_all_attributes)
    target = create(:member, :active, :events_administrator, :with_all_attributes, group: owner.group)
    sign_in_as owner.user

    visit edit_group_member_roles_path(target.group, target)
    check "Owner"

    expect(role_switches).to eq [ [ "owner", true, false, "Manages everything, including the group itself and members' roles." ], [ "administrator", true, true, "Manages members and events. Already part of the Owner role." ], [ "events_administrator", true, true, "Manages the group's events. Already part of the Owner role." ], [ "members_administrator", true, true, "Manages the group's members. Already part of the Owner role." ] ]

    uncheck "Owner"

    expect(role_switches).to eq [ [ "owner", false, false, "Manages everything, including the group itself and members' roles." ], [ "administrator", false, false, "Manages members and events." ], [ "events_administrator", true, false, "Manages the group's events." ], [ "members_administrator", false, false, "Manages the group's members." ] ]
  end

  # WHY: GHI-547 N3. A locked switch posts nothing, so a save stores the broader role alone and drops the narrower one it includes.
  it "saves the broader role alone, dropping a held role it locks" do
    owner  = create(:member, :active, :owner, :with_all_attributes)
    target = create(:member, :active, :events_administrator, :with_all_attributes, group: owner.group)
    sign_in_as owner.user

    visit edit_group_member_roles_path(target.group, target)
    check "Administrator"
    click_button "Save changes"

    expect(page).to have_text "Roles were successfully updated."
    expect(target.reload.role_names).to eq [ "administrator" ]
  end

  # WHY: GHI-547 N3. The save says whether there is anything to save: No changes to save, disabled, until a switch changes what it would post, and again once the switches are back where they were.
  it "offers No changes to save, disabled, while the switches hold what the member holds" do
    owner  = create(:member, :active, :owner, :with_all_attributes)
    target = create(:member, :active, :administrator, :with_all_attributes, group: owner.group)
    sign_in_as owner.user

    visit edit_group_member_roles_path(target.group, target)

    expect(page).to have_css("main [data-implied]", count: 2).and have_button("No changes to save", disabled: true)
  end

  # WHY: GHI-547 AC4. Back after Cancel draws the roles the member holds, never switches moved and left unsaved under a save that says there is nothing to save.
  it "draws the member's own roles again when Back returns from Cancel" do
    owner  = create(:member, :active, :owner, :with_all_attributes)
    target = create(:member, :active, :events_administrator, :with_all_attributes, group: owner.group)
    sign_in_as owner.user

    visit edit_group_member_roles_path(target.group, target)
    check "Members administrator"
    click_link "Cancel"
    go_back

    expect(page).to have_unchecked_field("Members administrator").and have_button("No changes to save", disabled: true)
  end

  # WHY: GHI-547 N3.
  it "offers Save changes once a switch changes what the save would post" do
    owner  = create(:member, :active, :owner, :with_all_attributes)
    target = create(:member, :active, :with_all_attributes, group: owner.group)
    sign_in_as owner.user

    visit edit_group_member_roles_path(target.group, target)
    check "Members administrator"

    expect(page).to have_button("Save changes", disabled: false).and have_no_text("No changes to save")
  end

  # WHY: GHI-547 N3.
  it "goes back to No changes to save once the switch is turned back by hand" do
    owner  = create(:member, :active, :owner, :with_all_attributes)
    target = create(:member, :active, :with_all_attributes, group: owner.group)
    sign_in_as owner.user

    visit edit_group_member_roles_path(target.group, target)
    check "Members administrator"
    uncheck "Members administrator"

    expect(page).to have_button("No changes to save", disabled: true)
  end

  # WHY: GHI-676 AC3. The save redirects to the member as a new history entry, so the list the member was opened from has to travel through the roles form to come back.
  it "returns the member's chevron to the list it was opened from after the roles are saved" do
    owner  = create(:member, :active, :owner)
    create(:member, :active, :events_administrator, group: owner.group, user: create(:user, :with_full_profile, first_name: "Ben", last_name: "Cole"))
    sign_in_as owner.user

    visit group_members_path(owner.group, role: [ "events_administrator" ])
    left = open_from_the_list "Ben Cole", list: group_members_path(owner.group)
    revoke_on_the_open_member "Events administrator"
    click_link "Back"

    expect(page).to have_current_path(left, url: true)
  end

  def revoke_on_the_open_member(role)
    click_link "Edit roles"
    uncheck role
    click_button "Save changes"
    # WHY: the roles form's chevron is a "Back" too, so the member's own title is waited for before the next press.
    find "h1", exact_text: "Member"
  end

  # WHY: a switch paints its knob and edge in its `--input-color`, over the page's own colour, so whether it paints success green is its computed colour against a probe of the theme's token in the same place, as the request sheet's email switch is checked; its transition is waited out first.
  def role_switch_colour(name)
    page.evaluate_async_script(<<~JS)
      const done = arguments[0]
      const toggle = document.querySelector(`main input[role=switch][value=#{name}]`)
      Promise.all(toggle.getAnimations().map(animation => animation.finished)).then(() => {
        const probe = toggle.parentElement.appendChild(document.createElement("span"))
        probe.style.color = "var(--color-success)"
        const same = getComputedStyle(probe).color === getComputedStyle(toggle).color
        probe.remove()
        done([ toggle.checked, same ])
      })
    JS
  end

  # WHY: each switch as the reader hears it: its role, whether it shows on, whether it is locked, and its accessible description, the note included once while it is locked.
  def role_switches
    page.evaluate_script(<<~JS)
      [...document.querySelectorAll("main input[role=switch]")].map((box) => [ box.value, box.checked, box.disabled, box.getAttribute("aria-describedby").split(" ").map((id) => document.getElementById(id).textContent).join(" ").replace(/\s+/g, " ").trim() ])
    JS
  end

  # WHY: how far a roles table's Description column starts from the table's left edge, as laid out.
  def description_start(table)
    page.evaluate_script(%((() => { const table = document.querySelector("#{table}"); return table.querySelectorAll("thead th")[1].getBoundingClientRect().left - table.getBoundingClientRect().left })()))
  end
end
