require "rails_helper"

# Only what a browser adds. Which facts the screen states, and Edit roles and the bin per reader,
# are `spec/requests/members_spec.rb`'s assertions; the roles page is `spec/system/member_roles_page_spec.rb`'s.
# What is left: that the badges, the contact card and the Roles tab paint, that the screen, its
# description list and tab row included, has no accessibility violations, where its copy buttons,
# tabs, timeline and role rows land once laid out, and what the bin does once pressed.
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

  # WHY: GHI-594 AC13 and GHI-576 AC4; on a desktop the member manages an event, and the Manages tab is open.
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

  # WHY: GHI-594 AC13 and GHI-576 AC4.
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

    expect(measure(%([ ...document.querySelectorAll("#status_history .timeline > li") ].map((row) => { const dot = row.querySelector(".timeline-middle > span").getBoundingClientRect(), status = row.querySelector(".timeline-end .font-semibold").getBoundingClientRect(); return Math.round((dot.top + dot.height / 2) - (status.top + status.height / 2)) })))).to eq [ 0, 0, 0 ]
  end

  # WHY: measured, because daisyUI's own 4px width rule competes with the 2px utility.
  it "draws the line joining the timeline's dots 2px wide" do
    actor  = create(:member, :active, :members_administrator)
    target = create(:member, :active, group: actor.group, status_starts_on: 1.month.ago.to_date)
    target.change_status(:paused, starts_on: 2.weeks.ago.to_date, updater: actor)
    sign_in_as actor.user
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target, tab: "status_history")

    expect(measure(%([ ...document.querySelectorAll("#status_history .timeline hr") ].map((line) => line.getBoundingClientRect().width)))).to eq [ 2, 2 ]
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

    expect(measure(%([ ...document.querySelectorAll("#status_history .timeline > li") ].map((row) => { const dot = row.querySelector(".timeline-middle > span").getBoundingClientRect(), above = row.querySelector(":scope > hr:first-child"), below = row.querySelector(":scope > hr:last-child"); return [ above && Math.round(dot.top - above.getBoundingClientRect().bottom), below && Math.round(below.getBoundingClientRect().top - dot.bottom) ] })))).to eq [ [ nil, 3 ], [ 3, 3 ], [ 3, nil ] ]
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

  # WHY: #582 AC1 and AC5; a member holding no role reads their own history, its updater in the text colour the dates beside it use.
  it "sets the table's updater in the text colour on a member's own history, with no accessibility violations" do
    reader = create(:member, :active, :with_all_attributes)
    sign_in_as reader.user
    resize_to [ 1280, 800 ]

    visit group_member_path(reader.group, reader, tab: "status_history")
    expect(page).to have_css("#status_history table a.link")

    colours = page.evaluate_script("(() => { const row = document.querySelector('#status_history table tbody tr'); return [ getComputedStyle(row.querySelector('a.link')).color, getComputedStyle(row.children[1]).color ] })()")
    expect(colours.uniq.size).to eq 1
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

  # WHY: GHI-547 AC4; an owner gets every control the member page draws, Edit roles and the bin included, and Edit roles opens the switches. A literal name, because the bin is found by its label, which carries the name, and a Faker draw carrying an apostrophe ended the selector's string early.
  it "offers an owner Edit roles and the bin on a phone, with no accessibility violations" do
    owner  = create(:member, :active, :owner, :with_all_attributes)
    target = create(:member, :active, :events_administrator, :with_all_attributes, group: owner.group, user: create(:user, :with_full_profile, first_name: "Ben", last_name: "Cole"))
    sign_in_as owner.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target)

    expect(rendered_colour_scheme).to eq "light"
    expect(page).to have_css("##{ActionView::RecordIdentifier.dom_id(target)} button[aria-label='Remove Ben Cole']").and have_link("Edit roles").and be_accessible

    click_link "Edit roles"

    expect(page).to have_current_path edit_group_member_roles_path(target.group, target)
  end

  # WHY: GHI-547 AC2 and AC3, as a member who may not edit reads them.
  it "has no accessibility violations for a member who may not edit, rows or none, in light and dark" do
    reader = create(:member, :active, :with_all_attributes, user: create(:user, :with_full_profile, first_name: "Ben", last_name: "Cole"))
    holder = create(:member, :active, :events_administrator, :with_all_attributes, group: reader.group)
    sign_in_as reader.user

    prefer_colour_scheme :light
    visit group_member_path(holder.group, holder)
    expect(page).to have_css("#roles tbody tr").and be_accessible

    prefer_colour_scheme :dark
    visit group_member_path(reader.group, reader)
    expect(page).to have_text("Ben Cole holds no roles.").and be_accessible
  end

  # WHY: GHI-547 AC9's phone half: the heading row hides and the description stacks under its role, so the table reads as a list with a line between rows only.
  it "draws the Roles tab as a list on a phone, a line between rows and none under the last" do
    owner  = create(:member, :active, :owner, :with_all_attributes)
    target = create(:member, :active, :with_all_attributes, group: owner.group, roles: [ build(:role, name: "events_administrator"), build(:role, name: "members_administrator") ])
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target)

    expect(roles_layout("#roles table")).to eq({ "head" => [], "columns" => 1, "lines" => [ "1px", "0px" ] })
  end

  # WHY: GHI-547 AC9's desktop half: the Status history table's shape, Role and Description columns and every line kept.
  it "draws the Roles tab as a table on a desktop, every line kept" do
    owner  = create(:member, :active, :owner, :with_all_attributes)
    target = create(:member, :active, :with_all_attributes, group: owner.group, roles: [ build(:role, name: "events_administrator"), build(:role, name: "members_administrator") ])
    sign_in_as owner.user
    resize_to ViewportHelper::DESKTOP

    visit group_member_path(target.group, target)

    expect(roles_layout("#roles table")).to eq({ "head" => [ "ROLE", "DESCRIPTION" ], "columns" => 2, "lines" => [ "1px", "1px" ] })
  end

  # WHY: GHI-547 AC8.
  it "removes the member through the bin's confirm sheet and lands on the roster" do
    actor  = create(:member, :active, :members_administrator, :with_all_attributes)
    target = create(:member, :with_all_attributes, group: actor.group, user: create(:user, :with_full_profile, first_name: "Ben", last_name: "Cole"))
    sign_in_as actor.user

    visit group_member_path(actor.group, target)
    open_sheet { click_button "Remove Ben Cole" }
    within("dialog[open]") { click_button "Remove" }

    expect(page).to have_current_path group_members_path(actor.group)
    expect(page).to have_text "Member was successfully destroyed."
    expect(Member.exists?(target.id)).to be false
  end

  # WHY: #537 AC5, the sheet asks before anything goes, then the removal lands on the roster with its notice.
  it "removes an invited member through the bin's confirm sheet and lands on the roster" do
    owner   = create(:member, :active, :owner, :with_all_attributes)
    invited = create(:member, :invited, :with_all_attributes, group: owner.group, user: create(:user, :with_full_profile, first_name: "Ben", last_name: "Cole"))
    sign_in_as owner.user

    visit group_member_path(owner.group, invited)
    open_sheet { click_button "Remove Ben Cole" }

    expect(page).to paint("dialog[open] .modal-box").and be_accessible
    expect(Member.exists?(invited.id)).to be true

    within("dialog[open]") { click_button "Remove" }

    expect(page).to have_current_path group_members_path(owner.group)
    expect(page).to have_text "Member was successfully destroyed."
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

    expect(measure(%((() => { const h2 = document.querySelector("##{ActionView::RecordIdentifier.dom_id(target)} h2"), node = h2.firstChild, text = node.textContent, linesOf = (word) => { const range = document.createRange(), start = text.indexOf(word); range.setStart(node, start); range.setEnd(node, start + word.length); return new Set([ ...range.getClientRects() ].map((rect) => Math.round(rect.top))).size }; return [ Math.round(h2.getBoundingClientRect().height), [ "Derick", "Runolfsdottir-", "Featherstonehaugh" ].map(linesOf) ] })()))).to eq [ 90, [ 1, 1, 1 ] ]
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
    expect(measure(%((() => { const glyph = document.querySelector("main button[aria-label$=' email'] [data-clipboard-target='idle'] svg").getBoundingClientRect(), email = document.querySelector("main dd a[title]").getBoundingClientRect(); return Math.round(glyph.left - email.right) })()))).to eq 12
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

  # WHY: GHI-576 AC2. The date is no control, so pressing it is pressing the row. Pressed by its coordinates, because Cuprite refuses to click an element something else covers, and being covered by the name's link is the point.
  it "lands on an event from its Manages row's date on a phone" do
    owner = create(:member, :active, :owner)
    target = create(:member, :active, group: owner.group)
    event = create(:event, group: owner.group, creator: owner, manager: target)
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target, tab: "manages")
    x, y = settled.find("#manages li .text-xs").evaluate_script("(box => [ box.left + box.width / 2, box.top + box.height / 2 ])(this.getBoundingClientRect())")
    page.driver.browser.mouse.click(x:, y:)

    expect(page).to have_current_path group_event_path(owner.group, event)
  end

  # WHY: GHI-576 AC2. The row's right column holds nothing, so the press lands on the row itself rather than on its name or date.
  it "lands on an event from its Manages row's empty end on a desktop" do
    owner = create(:member, :active, :owner)
    target = create(:member, :active, group: owner.group)
    event = create(:event, group: owner.group, creator: owner, manager: target)
    sign_in_as owner.user
    resize_to [ 1280, 800 ]

    visit group_member_path(target.group, target, tab: "manages")
    x, y = settled.find("#manages li").evaluate_script("(box => [ box.right - 8, box.top + box.height / 2 ])(this.getBoundingClientRect())")
    page.driver.browser.mouse.click(x:, y:)

    expect(page).to have_current_path group_event_path(owner.group, event)
  end

  # WHY: the gap between letters is what reads, so Joined's row sits 8px from the name's while the badges sit 12px from Joined's. A literal name, because a long Faker name, as Wendolyn Anderson, wraps onto a second line at 390px and doubles the name row.
  it "spaces the name, Joined and badges rows so their letters sit evenly apart" do
    reader = create(:member, :active, :members_administrator)
    target = create(:member, :active, :events_administrator, group: reader.group, user: create(:user, first_name: "Ben", last_name: "Cole"))
    sign_in_as reader.user
    resize_to ViewportHelper::MOBILE

    visit group_member_path(target.group, target)

    expect(measure(%((() => { const rows = [ ...document.querySelectorAll("##{ActionView::RecordIdentifier.dom_id(target)} > .avatar + div > *") ].map((row) => row.getBoundingClientRect()); return [ rows[1].top - rows[0].bottom, rows[2].top - rows[1].bottom, rows[0].height ] })()))).to eq [ 8, 12, 30 ]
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

    expect(measure(%([ ...document.querySelectorAll("main dd a.link") ].map((link) => { const line = link.getBoundingClientRect(), icon = link.parentElement.querySelector("svg").getBoundingClientRect(); return (icon.top + icon.height / 2) - (line.top + line.height / 2) })))).to eq [ 1, 1 ]
  end

  # WHY: each copy button sits on its value's fact line, so each copy glyph is the inline size.
  it "draws its copy icons at 16px" do
    reader = create(:member, :active, :members_administrator)
    target = create(:member, :active, :with_all_attributes, group: reader.group)
    sign_in_as reader.user

    visit group_member_path(target.group, target)

    expect(measure(%([ "button[aria-label$=' email']", "button[aria-label$=' mobile number']" ].map((control) => document.querySelector(`main ${control} svg`).getBoundingClientRect().width)))).to eq [ 16, 16 ]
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

  # WHY: GHI-676 AC4. The list the member was opened from belongs to that history entry, so a fresh visit to the same member starts with none.
  it "points the chevron at the members list's root on a fresh visit to a member opened from the list before" do
    owner  = create(:member, :active, :owner)
    target = create(:member, :active, :events_administrator, group: owner.group, user: create(:user, :with_full_profile, first_name: "Ben", last_name: "Cole"))
    sign_in_as owner.user

    visit group_members_path(owner.group, role: [ "events_administrator" ])
    settled.click_link "Ben Cole"
    expect(page).to have_current_path group_member_path(owner.group, target)
    visit group_member_path(owner.group, target)
    settled.click_link "Back"

    expect(page).to have_current_path group_members_path(owner.group)
  end

  # WHY: #370 AC2, walked in the browser, since only the browser can tell that the copy wrote the clipboard and confirmed it on the screen it was pressed on.
  context "with the copy buttons" do
    def clipboard(permission, setting)
      # WHY: granted or denied in the browser context Cuprite opened for this session rather than Chrome's default one, where a setting reaches no page here.
      page.driver.browser.page.command("Browser.setPermission", origin: page.evaluate_script("location.origin"), browserContextId: page.driver.browser.page.context_id, permission: { name: permission }, setting:)
    end

    it "copies the email and confirms it on the button" do
      reader = create(:member, :active)
      target = create(:member, :active, group: reader.group, user: create(:user, first_name: "Ben", last_name: "Cole"))
      sign_in_as reader.user

      visit group_member_path(target.group, target)
      clipboard "clipboard-read", "granted"
      click_on "Copy Ben Cole's email"

      expect(page).to have_css "button[aria-label$=' email'] [data-clipboard-target='done']:not([hidden])", visible: :all
      expect(page).to have_css "[role='status'].sr-only", exact_text: "Email copied", visible: :all
      expect(page.evaluate_async_script("navigator.clipboard.readText().then(arguments[0])")).to eq target.email
      expect(page).to have_current_path group_member_path(target.group, target)
    end

    it "copies the mobile and confirms it on the button" do
      reader = create(:member, :active)
      target = create(:member, :active, group: reader.group, user: create(:user, first_name: "Ben", last_name: "Cole"))
      sign_in_as reader.user

      visit group_member_path(target.group, target)
      clipboard "clipboard-read", "granted"
      click_on "Copy Ben Cole's mobile number"

      expect(page).to have_css "button[aria-label$=' mobile number'] [data-clipboard-target='done']:not([hidden])", visible: :all
      expect(page).to have_css "[role='status'].sr-only", exact_text: "Mobile number copied", visible: :all
      expect(page.evaluate_async_script("navigator.clipboard.readText().then(arguments[0])")).to eq target.mobile_phone
    end

    it "turns the check back into the copy icon" do
      reader = create(:member, :active)
      target = create(:member, :active, group: reader.group, user: create(:user, first_name: "Ben", last_name: "Cole"))
      sign_in_as reader.user

      visit group_member_path(target.group, target)
      click_on "Copy Ben Cole's email"

      expect(page).to have_css "button[aria-label$=' email'] [data-clipboard-target='done']:not([hidden])", visible: :all
      expect(page).to have_css "button[aria-label$=' email'] [data-clipboard-target='idle']:not([hidden])", visible: :all, wait: 4
    end

    it "says so when the browser refuses the copy" do
      reader = create(:member, :active)
      target = create(:member, :active, group: reader.group, user: create(:user, first_name: "Ben", last_name: "Cole"))
      sign_in_as reader.user

      visit group_member_path(target.group, target)
      clipboard "clipboard-write", "denied"
      click_on "Copy Ben Cole's email"

      expect(page).to have_css "[role='status']:not(.sr-only)", text: "Couldn't copy. Select the email and copy it yourself."
    end
  end
end
