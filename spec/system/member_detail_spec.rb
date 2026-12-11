require "rails_helper"

# Only what a browser adds. Which facts the screen states, and the switches and Remove per reader,
# are `spec/requests/members_spec.rb`'s assertions. What is left: that the badges, the contact card
# and the Roles tab paint, that the screen, its description list and tab row included, has no
# accessibility violations, where its copy buttons, tabs, timeline and role rows land once laid
# out, and what the switches and Remove do once pressed.
RSpec.describe "The member detail page", type: :system do
  # WHY: GHI-594 AC13; a members administrator sees the tab row, and on a phone the Status history tab opens on its timeline.
  it "paints the member screen in light on a phone, with no accessibility violations" do
    reader = create(:member, :active, :members_administrator, :with_all_attributes)
    target = create(:member, :active, :events_administrator, :with_all_attributes, group: reader.group)
    sign_in_as reader.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target, tab: "status_history")

    expect(rendered_colour_scheme).to eq "light"
    expect(page).to paint "##{ActionView::RecordIdentifier.dom_id(target)} .badge-soft"
    expect(page).to paint ".card"
    expect(page).to have_css("main nav.tabs").and have_css("#status_history .timeline").and be_accessible
  end

  # WHY: GHI-594 AC13.
  it "paints the member screen in dark on a phone, with no accessibility violations" do
    reader = create(:member, :active, :members_administrator, :with_all_attributes)
    target = create(:member, :active, :events_administrator, :with_all_attributes, group: reader.group)
    sign_in_as reader.user
    prefer_colour_scheme :dark
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target, tab: "status_history")

    expect(rendered_colour_scheme).to eq "dark"
    expect(page).to paint "##{ActionView::RecordIdentifier.dom_id(target)} .badge-soft"
    expect(page).to paint ".card"
    expect(page).to have_css("main nav.tabs").and have_css("#status_history .timeline").and be_accessible
  end

  # WHY: GHI-594 AC13; on a desktop the member manages an event, and the Manages tab is open.
  it "has no accessibility violations in light on a desktop, the Manages tab open" do
    reader = create(:member, :active, :members_administrator, :with_all_attributes)
    target = create(:member, :active, :events_administrator, :with_all_attributes, group: reader.group)
    create(:event, group: reader.group, manager: target)
    sign_in_as reader.user
    prefer_colour_scheme :light
    resize_to [ 1280, 800 ]

    visit group_member_path(target.group, target, tab: "manages")

    expect(rendered_colour_scheme).to eq "light"
    expect(page).to have_css("main nav.tabs").and have_css("#manages").and be_accessible
  end

  # WHY: GHI-594 AC13.
  it "has no accessibility violations in dark on a desktop, the Manages tab open" do
    reader = create(:member, :active, :members_administrator, :with_all_attributes)
    target = create(:member, :active, :events_administrator, :with_all_attributes, group: reader.group)
    create(:event, group: reader.group, manager: target)
    sign_in_as reader.user
    prefer_colour_scheme :dark
    resize_to [ 1280, 800 ]

    visit group_member_path(target.group, target, tab: "manages")

    expect(rendered_colour_scheme).to eq "dark"
    expect(page).to have_css("main nav.tabs").and have_css("#manages").and be_accessible
  end

  # WHY: GHI-595 AC5; a members administrator sees all three tabs on a phone, the Created tab open.
  it "has no accessibility violations in light on a phone, the Created tab open" do
    reader = create(:member, :active, :members_administrator, :with_all_attributes)
    target = create(:member, :active, :with_all_attributes, group: reader.group)
    create(:event, group: reader.group, creator: target, manager: target)
    sign_in_as reader.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target, tab: "created")

    expect(rendered_colour_scheme).to eq "light"
    expect(page).to have_css("main nav.tabs").and have_css("#created li").and be_accessible
  end

  # WHY: GHI-595 AC5.
  it "has no accessibility violations in dark on a phone, the Created tab open" do
    reader = create(:member, :active, :members_administrator, :with_all_attributes)
    target = create(:member, :active, :with_all_attributes, group: reader.group)
    create(:event, group: reader.group, creator: target, manager: target)
    sign_in_as reader.user
    prefer_colour_scheme :dark
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target, tab: "created")

    expect(rendered_colour_scheme).to eq "dark"
    expect(page).to have_css("main nav.tabs").and have_css("#created li").and be_accessible
  end

  # WHY: GHI-594 AC2; the status colour is a class Tailwind has to compile, so only a browser sees it paint.
  it "paints the status badge in its colour, in light" do
    reader = create(:member, :active)
    target = create(:member, :paused, :events_administrator, group: reader.group)
    sign_in_as reader.user
    prefer_colour_scheme :light

    visit group_member_path(target.group, target)

    expect(rendered_colour_scheme).to eq "light"
    expect(page).to paint "##{ActionView::RecordIdentifier.dom_id(target)} .badge-warning"
  end

  # WHY: GHI-594 AC2.
  it "paints the status badge in its colour, in dark" do
    reader = create(:member, :active)
    target = create(:member, :paused, :events_administrator, group: reader.group)
    sign_in_as reader.user
    prefer_colour_scheme :dark

    visit group_member_path(target.group, target)

    expect(rendered_colour_scheme).to eq "dark"
    expect(page).to paint "##{ActionView::RecordIdentifier.dom_id(target)} .badge-warning"
  end

  # WHY: GHI-594 AC2; the invited and inactive badges take classes no other example paints, and an uncompiled class leaves the markup right and the badge bare; a soft badge paints a default tint without its colour class, so the invited one is matched against the theme's info colour.
  it "paints the invited badge in the info colour and the inactive badge as a ghost" do
    reader  = create(:member, :active, :members_administrator)
    invited = create(:member, :invited, group: reader.group)
    gone    = create(:member, :inactive, group: reader.group)
    sign_in_as reader.user

    visit group_member_path(invited.group, invited)
    expect(page).to paint "##{ActionView::RecordIdentifier.dom_id(invited)} .badge-info"
    expect(page.evaluate_script(%((() => { const badge = document.querySelector("##{ActionView::RecordIdentifier.dom_id(invited)} .badge-info"), ink = document.createElement("span"); ink.className = "text-info"; badge.after(ink); return getComputedStyle(badge).color == getComputedStyle(ink).color })()))).to be true

    visit group_member_path(gone.group, gone)
    expect(page).to paint "##{ActionView::RecordIdentifier.dom_id(gone)} .badge-ghost"
  end

  # WHY: GHI-477 AC1; which drawing of the history shows is the `sm` breakpoint's, so only a browser sees it.
  it "draws the status history as a timeline on a phone, its current change's dot painted and the table hidden" do
    actor  = create(:member, :active, :members_administrator, :with_all_attributes)
    target = create(:member, :active, :with_all_attributes, group: actor.group)
    sign_in_as actor.user
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target, tab: "status_history")

    expect(page).to have_css "#status_history .timeline"
    expect(page).to have_css "#status_history table", visible: :hidden
    expect(page).to paint "#status_history .timeline-middle .bg-primary"
    expect(page).to be_accessible
  end

  # WHY: GHI-594 AC11; measured, because where daisyUI's grid puts a dot is only known once a browser has laid it out.
  it "centres each timeline dot on the line of the status it marks" do
    actor  = create(:member, :active, :members_administrator)
    target = create(:member, :active, group: actor.group, status_starts_on: 1.month.ago.to_date)
    target.change_status(:paused, starts_on: 2.weeks.ago.to_date, updater: actor)
    target.change_status(:active, starts_on: 1.week.ago.to_date, updater: actor)
    sign_in_as actor.user
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target, tab: "status_history")

    expect(page.evaluate_script(%([ ...document.querySelectorAll("#status_history .timeline > li") ].map((row) => { const dot = row.querySelector(".timeline-middle > span").getBoundingClientRect(), status = row.querySelector(".timeline-end .font-semibold").getBoundingClientRect(); return Math.round((dot.top + dot.height / 2) - (status.top + status.height / 2)) })))).to eq [ 0, 0, 0 ]
  end

  # WHY: measured, because daisyUI's own 4px width rule competes with the 2px utility.
  it "draws the line joining the timeline's dots 2px wide" do
    actor  = create(:member, :active, :members_administrator)
    target = create(:member, :active, group: actor.group, status_starts_on: 1.month.ago.to_date)
    target.change_status(:paused, starts_on: 2.weeks.ago.to_date, updater: actor)
    sign_in_as actor.user
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target, tab: "status_history")

    expect(page.evaluate_script(%([ ...document.querySelectorAll("#status_history .timeline hr") ].map((line) => line.getBoundingClientRect().width)))).to eq [ 2, 2 ]
  end

  # WHY: GHI-594 AC12, at the 3px the owner asked for; the line stops short of each dot, above and below, so a dot never sits on it.
  it "stops the line joining the timeline's dots 3px short of each dot" do
    actor  = create(:member, :active, :members_administrator)
    target = create(:member, :active, group: actor.group, status_starts_on: 1.month.ago.to_date)
    target.change_status(:paused, starts_on: 2.weeks.ago.to_date, updater: actor)
    target.change_status(:active, starts_on: 1.week.ago.to_date, updater: actor)
    sign_in_as actor.user
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target, tab: "status_history")

    expect(page.evaluate_script(%([ ...document.querySelectorAll("#status_history .timeline > li") ].map((row) => { const dot = row.querySelector(".timeline-middle > span").getBoundingClientRect(), above = row.querySelector(":scope > hr:first-child"), below = row.querySelector(":scope > hr:last-child"); return [ above && Math.round(dot.top - above.getBoundingClientRect().bottom), below && Math.round(below.getBoundingClientRect().top - dot.bottom) ] })))).to eq [ [ nil, 3 ], [ 3, 3 ], [ 3, nil ] ]
  end

  # WHY: GHI-477 AC1.
  it "draws the status history as a table on a desktop, with the timeline hidden" do
    actor  = create(:member, :active, :members_administrator, :with_all_attributes)
    target = create(:member, :active, :with_all_attributes, group: actor.group)
    sign_in_as actor.user
    resize_to [ 1280, 800 ]

    visit group_member_path(target.group, target, tab: "status_history")

    expect(page).to have_css "#status_history table"
    expect(page).to have_css "#status_history .timeline", visible: :hidden
    expect(page).to be_accessible
  end

  # WHY: GHI-567 AC1, AC3; the suite's browser cannot hover, as a phone cannot, so the updater's mark has to show at rest.
  it "underlines the timeline's updater where nothing hovers, in light, with no accessibility violations" do
    actor  = create(:member, :active, :members_administrator, :with_all_attributes)
    target = create(:member, :active, :with_all_attributes, group: actor.group)
    sign_in_as actor.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target, tab: "status_history")

    expect(rendered_colour_scheme).to eq "light"
    expect(page.evaluate_script("[...document.querySelectorAll('#status_history .timeline a.link')].map((a) => getComputedStyle(a).textDecorationLine)")).to eq %w[ underline ]
    expect(page).to be_accessible
  end

  # WHY: GHI-567 AC1, AC3.
  it "underlines the timeline's updater where nothing hovers, in dark, with no accessibility violations" do
    actor  = create(:member, :active, :members_administrator, :with_all_attributes)
    target = create(:member, :active, :with_all_attributes, group: actor.group)
    sign_in_as actor.user
    prefer_colour_scheme :dark
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target, tab: "status_history")

    expect(rendered_colour_scheme).to eq "dark"
    expect(page.evaluate_script("[...document.querySelectorAll('#status_history .timeline a.link')].map((a) => getComputedStyle(a).textDecorationLine)")).to eq %w[ underline ]
    expect(page).to be_accessible
  end

  # WHY: GHI-567 AC1, AC3; a tablet draws the table and cannot hover either.
  it "underlines the table's updater where nothing hovers, with no accessibility violations" do
    actor  = create(:member, :active, :members_administrator, :with_all_attributes)
    target = create(:member, :active, :with_all_attributes, group: actor.group)
    sign_in_as actor.user
    resize_to [ 1280, 800 ]

    visit group_member_path(target.group, target, tab: "status_history")

    expect(page.evaluate_script("[...document.querySelectorAll('#status_history table a.link')].map((a) => getComputedStyle(a).textDecorationLine)")).to eq %w[ underline ]
    expect(page).to be_accessible
  end

  # WHY: GHI-594 AC7, AC9; the open tab's underline is drawn as the lists draw theirs, and picking a tab has to land in a browser; that the picked panel shows alone is the request spec's.
  it "picks the Status history tab, landing on its panel under the underlined tab" do
    actor  = create(:member, :active, :members_administrator)
    target = create(:member, :active, group: actor.group)
    create(:event, group: actor.group, manager: target)
    sign_in_as actor.user

    visit group_member_path(target.group, target)
    click_link "Status history (1 change)"

    expect(page).to have_css "#status_history"
    expect(page.evaluate_script(%((() => { const tab = document.querySelector("main nav.tabs a[aria-current='page']"), ink = document.createElement("span"); ink.className = "text-primary"; tab.after(ink); const under = getComputedStyle(tab); return [ under.borderBottomWidth, under.borderBottomColor == getComputedStyle(ink).color ] })()))).to eq [ "2px", true ]
    expect(page).to be_accessible
  end

  it "opens a change's edit page from its pencil" do
    actor  = create(:member, :active, :members_administrator, :with_all_attributes)
    target = create(:member, :active, :with_all_attributes, group: actor.group)
    sign_in_as actor.user
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target, tab: "status_history")
    click_link "Edit active from #{Date.current.strftime("%-d %b %Y")}"

    expect(page).to have_current_path edit_group_member_status_change_path(target.group, target, target.status_changes.sole)
    expect(page).to have_field "Start date", with: Date.current.iso8601
  end

  # WHY: GHI-547 AC4; an owner gets every control the member page draws, Edit roles and the bin included, and Edit roles opens the switches.
  it "offers an owner Edit roles and the bin on a phone, with no accessibility violations" do
    owner  = create(:member, :active, :owner, :with_all_attributes)
    target = create(:member, :active, :events_administrator, :with_all_attributes, group: owner.group)
    sign_in_as owner.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target)

    expect(rendered_colour_scheme).to eq "light"
    expect(page).to have_css("##{ActionView::RecordIdentifier.dom_id(target)} button[aria-label='Remove #{target.full_name}']").and have_link("Edit roles").and be_accessible

    click_link "Edit roles"

    expect(page).to have_current_path edit_group_member_roles_path(target.group, target)
  end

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

  # WHY: GHI-547 AC2 and AC3, as a member who may not edit reads them.
  it "has no accessibility violations for a member who may not edit, rows or none, in light and dark" do
    reader = create(:member, :active, :with_all_attributes)
    holder = create(:member, :active, :events_administrator, :with_all_attributes, group: reader.group)
    sign_in_as reader.user

    prefer_colour_scheme :light
    visit group_member_path(holder.group, holder)
    expect(page).to have_css("#roles tbody tr").and be_accessible

    prefer_colour_scheme :dark
    visit group_member_path(reader.group, reader)
    expect(page).to have_text("#{reader.full_name} holds no roles.").and be_accessible
  end

  # WHY: GHI-547 AC9's phone half: the heading row hides and the description stacks under its role, so the table reads as a list with a line between rows only.
  it "draws the Roles tab as a list on a phone, a line between rows and none under the last" do
    owner  = create(:member, :active, :owner, :with_all_attributes)
    target = create(:member, :active, :with_all_attributes, group: owner.group, roles: [ build(:role, name: "administrator"), build(:role, name: "events_administrator"), build(:role, name: "members_administrator") ])
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target)

    expect(roles_layout("#roles table")).to eq({ "head" => [], "columns" => 1, "lines" => [ "1px", "1px", "0px" ] })
  end

  # WHY: GHI-547 AC9's desktop half: the Status history table's shape, Role and Description columns and every line kept.
  it "draws the Roles tab as a table on a desktop, every line kept" do
    owner  = create(:member, :active, :owner, :with_all_attributes)
    target = create(:member, :active, :with_all_attributes, group: owner.group, roles: [ build(:role, name: "administrator"), build(:role, name: "events_administrator"), build(:role, name: "members_administrator") ])
    sign_in_as owner.user
    resize_to ViewportHelper::DESKTOP

    visit group_member_path(target.group, target)

    expect(roles_layout("#roles table")).to eq({ "head" => [ "ROLE", "DESCRIPTION" ], "columns" => 2, "lines" => [ "1px", "1px", "1px" ] })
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
    target = create(:member, :active, group: owner.group, roles: [ build(:role, name: "administrator"), build(:role, name: "events_administrator") ])
    sign_in_as owner.user

    visit edit_group_member_roles_path(target.group, target)
    uncheck "Administrator"
    uncheck "Events administrator"
    click_button "Save changes"

    expect(page).to have_current_path group_member_path(target.group, target)
    expect(page).to have_text("Roles were successfully updated.").and have_css("main nav.tabs a[aria-current=page]", text: "Roles (0)")
    expect(target.reload.roles).to be_empty
  end

  # WHY: GHI-547 N3. Which names a role implies is `spec/models/role_spec.rb`'s; that switching one on greys the rows those names belong to, and that the grey lifts again, only happens in a browser.
  it "greys the narrower roles while Owner is switched on, and lifts the grey once it is not" do
    owner  = create(:member, :active, :owner, :with_all_attributes)
    target = create(:member, :active, :with_all_attributes, group: owner.group)
    sign_in_as owner.user

    visit edit_group_member_roles_path(target.group, target)
    check "Owner"

    colour_of = ->(selector) { page.evaluate_script "getComputedStyle(document.querySelector(arguments[0])).color", selector }

    expect(page).to have_css "main [data-implied]", count: 3
    expect(colour_of["main [data-implied] label"]).not_to eq colour_of["main [data-role-implications-target=role]:not([data-implied]) label"]

    uncheck "Owner"

    expect(page).to have_no_css "main [data-implied]"
  end

  # WHY: GHI-547 N3. A locked switch shows on and says what includes it, so it is never offered as a change it cannot make; switching the broader role off hands each switch back the member's own state.
  it "locks the roles Owner includes, on and named, and hands each back its own state once Owner is off" do
    owner  = create(:member, :active, :owner, :with_all_attributes)
    target = create(:member, :active, :events_administrator, :with_all_attributes, group: owner.group)
    sign_in_as owner.user

    visit edit_group_member_roles_path(target.group, target)
    check "Owner"

    expect(role_switches).to eq [ [ "owner", true, false, "" ], [ "administrator", true, true, "Included with Owner." ], [ "events_administrator", true, true, "Included with Owner." ], [ "members_administrator", true, true, "Included with Owner." ] ]

    uncheck "Owner"

    expect(role_switches).to eq [ [ "owner", false, false, "" ], [ "administrator", false, false, "" ], [ "events_administrator", true, false, "" ], [ "members_administrator", false, false, "" ] ]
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

  # WHY: GHI-547 AC8.
  it "removes the member through the bin's confirm sheet and lands on the roster" do
    actor  = create(:member, :active, :members_administrator, :with_all_attributes)
    target = create(:member, :with_all_attributes, group: actor.group)
    sign_in_as actor.user

    visit group_member_path(actor.group, target)
    click_button "Remove #{target.full_name}"
    within("dialog[open]") { click_button "Remove" }

    expect(page).to have_current_path group_members_path(actor.group)
    expect(page).to have_text "Member was successfully destroyed."
    expect(Member.exists?(target.id)).to be false
  end

  # WHY: #368; the screen wraps a long name and mobile, and keeps the copy buttons inside it, a long email included.
  it "wraps a long one-word name and mobile inside the screen on a phone" do
    owner = create(:member, :active, :owner)
    target = create(:member, :active, group: owner.group, user: create(:user, first_name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious", last_name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious", email: "simpsoncalifragilisticexpialaciousannoyedgruntcious@example.com"))
    target.profile.update!(mobile_phone: "+38591234567890123456789012345678901234567890123")
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target)

    expect(gap_to_row_end("main button[aria-label$=' email']", "main .card-body")).to be >= 0
    expect(gap_to_row_end("main button[aria-label$=' mobile number']", "main .card-body")).to be >= 0
    expect(horizontal_overflow).to eq 0
  end

  # WHY: GHI-594 AC1; a heading names the member in full, breaking after a hyphen and between words, so this name takes three whole 30px lines at 360px; how a name wraps is geometry only a browser can measure.
  it "shows a hyphenated name in full on a narrow phone, keeping each part of it whole" do
    reader = create(:member, :active)
    target = create(:member, :active, group: reader.group, user: create(:user, first_name: "Derick", last_name: "Runolfsdottir-Featherstonehaugh", email: "derick@example.com"))
    sign_in_as reader.user
    resize_to [ 360, 640 ]

    visit group_member_path(target.group, target)

    expect(page.evaluate_script(%((() => { const h2 = document.querySelector("##{ActionView::RecordIdentifier.dom_id(target)} h2"), node = h2.firstChild, text = node.textContent, linesOf = (word) => { const range = document.createRange(), start = text.indexOf(word); range.setStart(node, start); range.setEnd(node, start + word.length); return new Set([ ...range.getClientRects() ].map((rect) => Math.round(rect.top))).size }; return [ Math.round(h2.getBoundingClientRect().height), [ "Derick", "Runolfsdottir-", "Featherstonehaugh" ].map(linesOf) ] })()))).to eq [ 90, [ 1, 1, 1 ] ]
  end

  it "wraps a long multi-word name and mobile inside the screen on a phone" do
    owner = create(:member, :active, :owner)
    target = create(:member, :active, group: owner.group, user: create(:user, first_name: "Maximilian Bartholomew Featherstonehaugh", last_name: "Montgomery Worthington Smythe"))
    target.profile.update!(mobile_phone: "+385 91 234 5678 extension 9012 the office desk")
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target)

    expect(gap_to_row_end("main button[aria-label$=' email']", "main .card-body")).to be >= 0
    expect(gap_to_row_end("main button[aria-label$=' mobile number']", "main .card-body")).to be >= 0
    expect(horizontal_overflow).to eq 0
  end

  # WHY: #370 AC5, as GHI-594 AC4 reshapes it; once the email can be copied it trims rather than wraps, up to its copy button at the row's end, whose glyph sits `text-icon`, 12px, after the trimmed text.
  it "trims a long email before its copy button on a phone" do
    owner = create(:member, :active, :owner)
    target = create(:member, :active, group: owner.group, user: create(:user, email: "simpsoncalifragilisticexpialaciousannoyedgruntcious@example.com"))
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target)

    expect(truncated?("main dd a[title]")).to be true
    expect(gap_to_row_end("main button[aria-label$=' email']", "main .card-body")).to eq 0
    expect(page.evaluate_script(%((() => { const glyph = document.querySelector("main button[aria-label$=' email'] [data-clipboard-target='idle'] svg").getBoundingClientRect(), email = document.querySelector("main dd a[title]").getBoundingClientRect(); return Math.round(glyph.left - email.right) })()))).to eq 12
    expect(horizontal_overflow).to eq 0
  end

  # WHY: #368; Manages trims a long event name, which links to the event's screen, so the list stays inside the screen.
  it "trims a long one-word managed event name on a phone" do
    owner = create(:member, :active, :owner)
    target = create(:member, :active, group: owner.group)
    create(:event, group: owner.group, creator: owner, manager: target, name: "SimpsoncalifragilisticexpialaciousannoyedgruntciousSimpsoncalifragilisticexpialaciousannoyedgruntcious")
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target, tab: "manages")

    expect(page).to have_css "#manages"
    expect(truncated?("#manages li a")).to be true
    expect(horizontal_overflow).to eq 0
  end

  it "trims a long multi-word managed event name on a phone" do
    owner = create(:member, :active, :owner)
    target = create(:member, :active, group: owner.group)
    create(:event, group: owner.group, creator: owner, manager: target, name: "The Extraordinarily Long Named Spring Concert Of The Riverside Community Choir")
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target, tab: "manages")

    expect(page).to have_css "#manages"
    expect(truncated?("#manages li a")).to be true
    expect(horizontal_overflow).to eq 0
  end

  # WHY: the gap between letters is what reads, so Joined's row sits 8px from the name's while the badges sit 12px from Joined's.
  it "spaces the name, Joined and badges rows so their letters sit evenly apart" do
    reader = create(:member, :active, :members_administrator)
    target = create(:member, :active, :events_administrator, group: reader.group)
    sign_in_as reader.user
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target)

    expect(page.evaluate_script(%((() => { const rows = [ ...document.querySelectorAll("##{ActionView::RecordIdentifier.dom_id(target)} > .avatar + div > *") ].map((row) => row.getBoundingClientRect()); return [ rows[1].top - rows[0].bottom, rows[2].top - rows[1].bottom, rows[0].height ] })()))).to eq [ 8, 12, 30 ]
  end

  # WHY: the contacts take the event page's 16px and Joined sits a step below at 14px; `card-sm` sets its body at 12px, so the contacts' size is a utility winning over daisyUI, which only a browser can measure.
  it "sets Joined at 14px on a 20px line, and the email and the mobile at 16px on a 24px line" do
    reader = create(:member, :active)
    target = create(:member, :active, :with_all_attributes, group: reader.group)
    sign_in_as reader.user

    visit group_member_path(target.group, target)

    expect(page.evaluate_script(%([ ...document.querySelectorAll("main [id^='member_'] > .avatar + div > p, main dd a.link") ].map((line) => [ getComputedStyle(line).fontSize, getComputedStyle(line).lineHeight ])))).to eq [ %w[ 14px 20px ], %w[ 16px 24px ], %w[ 16px 24px ] ]
  end

  # WHY: a fact icon centred on its line box reads high beside lowercase text, so each sits a pixel below that centre.
  it "sets each contact's fact icon 1px below the centre of its value's line" do
    reader = create(:member, :active)
    target = create(:member, :active, :with_all_attributes, group: reader.group)
    sign_in_as reader.user

    visit group_member_path(target.group, target)

    expect(page.evaluate_script(%([ ...document.querySelectorAll("main dd a.link") ].map((link) => { const line = link.getBoundingClientRect(), icon = link.parentElement.querySelector("svg").getBoundingClientRect(); return (icon.top + icon.height / 2) - (line.top + line.height / 2) })))).to eq [ 1, 1 ]
  end

  # WHY: each copy button sits on its value's fact line, so each copy glyph is the inline size.
  it "draws its copy icons at 16px" do
    reader = create(:member, :active, :members_administrator)
    target = create(:member, :active, :with_all_attributes, group: reader.group)
    sign_in_as reader.user

    visit group_member_path(target.group, target)

    expect(page.evaluate_script(%([ "button[aria-label$=' email']", "button[aria-label$=' mobile number']" ].map((control) => document.querySelector(`main ${control} svg`).getBoundingClientRect().width)))).to eq [ 16, 16 ]
  end

  # WHY: GHI-594 AC4; each copy button sits at its row's right edge, and each value is a link underlined at rest, on a phone.
  it "puts each copy button at its row's right edge and underlines each value, on a phone" do
    reader = create(:member, :active)
    target = create(:member, :active, :with_all_attributes, group: reader.group)
    sign_in_as reader.user
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target)

    expect(gap_to_row_end("main button[aria-label$=' email']", "main .card-body")).to eq 0
    expect(gap_to_row_end("main button[aria-label$=' mobile number']", "main .card-body")).to eq 0
    expect(page.evaluate_script("[...document.querySelectorAll('main dd a.link')].map((a) => getComputedStyle(a).textDecorationLine)")).to eq %w[ underline underline ]
  end

  # WHY: GHI-594 AC4.
  it "puts each copy button at its row's right edge and underlines each value, on a desktop" do
    reader = create(:member, :active)
    target = create(:member, :active, :with_all_attributes, group: reader.group)
    sign_in_as reader.user
    resize_to [ 1280, 800 ]

    visit group_member_path(target.group, target)

    expect(gap_to_row_end("main button[aria-label$=' email']", "main .card-body")).to eq 0
    expect(gap_to_row_end("main button[aria-label$=' mobile number']", "main .card-body")).to eq 0
    expect(page.evaluate_script("[...document.querySelectorAll('main dd a.link')].map((a) => getComputedStyle(a).textDecorationLine)")).to eq %w[ underline underline ]
  end

  # WHY: #370 AC2, walked in the browser, since only the browser can tell that the copy wrote the clipboard and confirmed it on the screen it was pressed on.
  context "with the copy buttons" do
    def clipboard(permission, setting)
      # WHY: granted or denied in the browser context Cuprite opened for this session rather than Chrome's default one, where a setting reaches no page here.
      page.driver.browser.page.command("Browser.setPermission", origin: page.evaluate_script("location.origin"), browserContextId: page.driver.browser.page.context_id, permission: { name: permission }, setting:)
    end

    it "copies the email and confirms it on the button" do
      reader = create(:member, :active)
      target = create(:member, :active, group: reader.group)
      sign_in_as reader.user

      visit group_member_path(target.group, target)
      clipboard "clipboard-read", "granted"
      click_on "Copy #{target.full_name}'s email"

      expect(page).to have_css "button[aria-label$=' email'] [data-clipboard-target='done']:not([hidden])", visible: :all
      expect(page).to have_css "[role='status'].sr-only", exact_text: "Email copied", visible: :all
      expect(page.evaluate_async_script("navigator.clipboard.readText().then(arguments[0])")).to eq target.email
      expect(page).to have_current_path group_member_path(target.group, target)
    end

    it "copies the mobile and confirms it on the button" do
      reader = create(:member, :active)
      target = create(:member, :active, group: reader.group)
      sign_in_as reader.user

      visit group_member_path(target.group, target)
      clipboard "clipboard-read", "granted"
      click_on "Copy #{target.full_name}'s mobile number"

      expect(page).to have_css "button[aria-label$=' mobile number'] [data-clipboard-target='done']:not([hidden])", visible: :all
      expect(page).to have_css "[role='status'].sr-only", exact_text: "Mobile number copied", visible: :all
      expect(page.evaluate_async_script("navigator.clipboard.readText().then(arguments[0])")).to eq target.mobile_phone
    end

    it "turns the check back into the copy icon" do
      reader = create(:member, :active)
      target = create(:member, :active, group: reader.group)
      sign_in_as reader.user

      visit group_member_path(target.group, target)
      click_on "Copy #{target.full_name}'s email"

      expect(page).to have_css "button[aria-label$=' email'] [data-clipboard-target='done']:not([hidden])", visible: :all
      expect(page).to have_css "button[aria-label$=' email'] [data-clipboard-target='idle']:not([hidden])", visible: :all, wait: 4
    end

    it "says so when the browser refuses the copy" do
      reader = create(:member, :active)
      target = create(:member, :active, group: reader.group)
      sign_in_as reader.user

      visit group_member_path(target.group, target)
      clipboard "clipboard-write", "denied"
      click_on "Copy #{target.full_name}'s email"

      expect(page).to have_css "[role='status']:not(.sr-only)", text: "Couldn't copy. Select the email and copy it yourself."
    end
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

  # WHY: a roles table as laid out: the heading row's words where it shows, how many cells of a row show, and the line under each row's first cell.
  def roles_layout(table)
    page.evaluate_script(<<~JS)
      (() => {
        const rows = [...document.querySelectorAll("#{table} tbody tr")]
        const head = [...document.querySelectorAll("#{table} thead th")].filter((th) => th.offsetParent).map((th) => th.innerText.trim())
        return { head, columns: [...rows[0].cells].filter((cell) => getComputedStyle(cell).display !== "none").length, lines: rows.map((row) => getComputedStyle(row.cells[0]).borderBottomWidth) }
      })()
    JS
  end

  # WHY: each switch as the reader sees it: its role, whether it shows on, whether it is locked, and the note naming what includes it.
  def role_switches
    page.evaluate_script(<<~JS)
      [...document.querySelectorAll("main input[role=switch]")].map((box) => [ box.value, box.checked, box.disabled, document.getElementById(box.getAttribute("aria-describedby").split(" ")[1]).textContent ])
    JS
  end

  # WHY: how far a roles table's Description column starts from the table's left edge, as laid out.
  def description_start(table)
    page.evaluate_script(%((() => { const table = document.querySelector("#{table}"); return table.querySelectorAll("thead th")[1].getBoundingClientRect().left - table.getBoundingClientRect().left })()))
  end
end
