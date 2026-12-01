require "rails_helper"

# Only what a browser adds. Which rows a given reader sees, and what each carries, is `spec/requests/events_spec.rb`'s assertion, and per the duplication rule in `.agents/testing.md` it does not come back here. The card the group's next event gets is `spec/system/group_home_spec.rb`'s.
#
# What no request spec can reach is how a row is laid out, where pressing a row's answer lands, and the filter sheet: its count following the picks, Clear all, the chips' ✕ and how its buttons stack.
RSpec.describe "The events list", type: :system do
  # A row puts its question in place, so answering it turns the question into the answer's icon at the row's end without leaving the list.
  it "answers a row in place, its question replaced by the answer's icon" do
    member = create(:member, :owner)
    next_event_for(member)
    event = create(:event, group: member.group, creator: member, status: :confirmed, starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours)
    create(:registration, event:, member:, status: :response_requested)
    sign_in_as member.user

    visit group_events_path(member.group)
    within("##{ActionView::RecordIdentifier.dom_id(event)}") { click_button "Maybe" }

    expect(page).to have_css "##{ActionView::RecordIdentifier.dom_id(event)} > svg[aria-label='you said maybe']"
    expect(page).to have_current_path group_events_path(member.group)
    expect(page).to have_no_css "##{ActionView::RecordIdentifier.dom_id(event)} form"
  end

  # WHY: #508 AC2. The status icon is no control, so pressing it is pressing the row. Pressed by its coordinates, because Cuprite refuses to click an element something else covers, and being covered by the name's link is the point.
  it "lands on an event's screen from anywhere on its row" do
    member = create(:member, :owner)
    event = next_event_for(member)
    sign_in_as member.user

    visit group_events_path(member.group)
    x, y = find("##{ActionView::RecordIdentifier.dom_id(event)} > svg").evaluate_script("(box => [ box.left + box.width / 2, box.top + box.height / 2 ])(this.getBoundingClientRect())")
    page.driver.browser.mouse.click(x:, y:)

    expect(page).to have_current_path group_event_path(member.group, event)
  end

  # WHY: GHI-566 AC1. The place is plain text under the name's stretched link, so a press on it is a press on the row.
  it "lands on an event's screen from its row's place" do
    member = create(:member, :owner)
    event = next_event_for(member)
    sign_in_as member.user

    visit group_events_path(member.group)
    x, y = find("##{ActionView::RecordIdentifier.dom_id(event)} div.min-w-0 [title='Community Hall']").evaluate_script("(box => [ box.left + box.width / 2, box.top + box.height / 2 ])(this.getBoundingClientRect())")
    page.driver.browser.mouse.click(x:, y:)

    expect(page).to have_current_path group_event_path(member.group, event)
  end

  # WHY: #508 AC3. A press lands on whatever is topmost under it, so every control on the row has to be the topmost element at its own centre rather than the name's overlay.
  it "keeps every control on a row above the link to its event" do
    member = create(:member, :owner)
    event = next_event_for(member)
    create(:registration, event:, member:, status: :response_requested)
    sign_in_as member.user
    page.current_window.resize_to(1280, 900)

    visit group_events_path(member.group)

    topmost = find_by_id(ActionView::RecordIdentifier.dom_id(event)).evaluate_script(<<~JS)
      [...this.querySelectorAll("a, button")].slice(1).map(control => (box => [ control.getAttribute("aria-label") || control.textContent.trim(), control.contains(document.elementFromPoint(box.left + box.width / 2, box.top + box.height / 2)) ])(control.getBoundingClientRect()))
    JS
    expect(topmost).to eq [ [ "Edit Tuesday rehearsal", true ], [ "Yes", true ], [ "Maybe", true ], [ "No", true ] ]
  end

  # WHY: #368; a row trims a long event and place name to one line each, so it stays two lines tall and keeps its pencil inside it, on Upcoming and on To do alike; the event's screen draws both whole.
  it "trims a long one-word event and place name in an Upcoming row on a phone" do
    member = create(:member, :owner)
    event = create(:event, group: member.group, creator: member, status: :unconfirmed, name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious", address: create(:address, name: "SimpsoncalifragilisticexpialaciousannoyedgruntciousSimpsoncalifragilisticexpialaciousannoyedgruntcious"), starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours)
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_events_path(member.group)

    expect(gap_to_row_end("##{ActionView::RecordIdentifier.dom_id(event)} a[aria-label^='Edit ']", "##{ActionView::RecordIdentifier.dom_id(event)}")).to be >= 0
    expect(truncated?("##{ActionView::RecordIdentifier.dom_id(event)} div.min-w-0 > a")).to be true
    expect(truncated?("##{ActionView::RecordIdentifier.dom_id(event)} div.min-w-0 span[title]")).to be true
    expect(horizontal_overflow).to eq 0
  end

  it "trims a long multi-word event and place name in an Upcoming row on a phone" do
    member = create(:member, :owner)
    event = create(:event, group: member.group, creator: member, status: :unconfirmed, name: "The Extraordinarily Long Named Spring Concert Of The Riverside Community Choir", address: create(:address, name: "The Extraordinarily Long Named Community Hall Of Greater Springfield"), starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours)
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_events_path(member.group)

    expect(gap_to_row_end("##{ActionView::RecordIdentifier.dom_id(event)} a[aria-label^='Edit ']", "##{ActionView::RecordIdentifier.dom_id(event)}")).to be >= 0
    expect(truncated?("##{ActionView::RecordIdentifier.dom_id(event)} div.min-w-0 > a")).to be true
    expect(truncated?("##{ActionView::RecordIdentifier.dom_id(event)} div.min-w-0 span[title]")).to be true
    expect(horizontal_overflow).to eq 0
  end

  it "trims a long one-word event and place name in a To do row on a phone" do
    member = create(:member, :owner)
    event = create(:event, group: member.group, creator: member, status: :unconfirmed, name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious", address: create(:address, name: "SimpsoncalifragilisticexpialaciousannoyedgruntciousSimpsoncalifragilisticexpialaciousannoyedgruntcious"), starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours)
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_events_path(member.group, scope: "to_do")

    expect(gap_to_row_end("##{ActionView::RecordIdentifier.dom_id(event)} a[aria-label^='Edit ']", "##{ActionView::RecordIdentifier.dom_id(event)}")).to be >= 0
    expect(truncated?("##{ActionView::RecordIdentifier.dom_id(event)} div.min-w-0 > a")).to be true
    expect(truncated?("##{ActionView::RecordIdentifier.dom_id(event)} div.min-w-0 span[title]")).to be true
    expect(horizontal_overflow).to eq 0
  end

  it "trims a long multi-word event and place name in a To do row on a phone" do
    member = create(:member, :owner)
    event = create(:event, group: member.group, creator: member, status: :unconfirmed, name: "The Extraordinarily Long Named Spring Concert Of The Riverside Community Choir", address: create(:address, name: "The Extraordinarily Long Named Community Hall Of Greater Springfield"), starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours)
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_events_path(member.group, scope: "to_do")

    expect(gap_to_row_end("##{ActionView::RecordIdentifier.dom_id(event)} a[aria-label^='Edit ']", "##{ActionView::RecordIdentifier.dom_id(event)}")).to be >= 0
    expect(truncated?("##{ActionView::RecordIdentifier.dom_id(event)} div.min-w-0 > a")).to be true
    expect(truncated?("##{ActionView::RecordIdentifier.dom_id(event)} div.min-w-0 span[title]")).to be true
    expect(horizontal_overflow).to eq 0
  end

  # A list row is a grid whose cells start at its top, so the status icon would sit level with the name rather than with the name and its meta line together.
  # A row that puts the question and carries the pencil, at phone width: the question has to start under the name, never in the pencil's column, which squeezed the name to a letter a line.
  it "puts a row's question under its name when the row also carries the pencil" do
    member = create(:member, :owner)
    next_event_for(member)
    registration = create(:registration, member:, status: :response_requested, event: create(:event, group: member.group, creator: member, status: :confirmed, starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_events_path(member.group)

    lefts = find_by_id(ActionView::RecordIdentifier.dom_id(registration.event)).evaluate_script(<<~JS)
      [ this.querySelector(":scope > div:not(.list-col-wrap)"), this.querySelector(":scope > .list-col-wrap") ].map(cell => Math.round(cell.getBoundingClientRect().left))
    JS
    expect(lefts.first).to eq lefts.last
  end

  it "centres a row's status icon on its name and meta line" do
    member = create(:member, :owner)
    event = past_event_for(member)
    sign_in_as member.user

    visit group_events_path(member.group, scope: "past")

    middles = find_by_id(ActionView::RecordIdentifier.dom_id(event)).evaluate_script(<<~JS)
      [ this.querySelector(":scope > svg"), this.querySelector(":scope > div") ].map(cell => cell.getBoundingClientRect()).map(rect => rect.top + rect.height / 2)
    JS
    expect(middles.first).to be_within(0.5).of(middles.last)
  end

  # The answer is the row's last cell, so it sits at the row's end in the colour the tally gives it, where it has to clear 3:1 on the page.
  it "draws the member's answer at the row's end, in its status colour" do
    member = create(:member, :owner)
    next_event_for(member)
    event = create(:event, group: member.group, creator: member, status: :confirmed, starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours)
    create(:registration, event:, member:, status: :yes)
    sign_in_as member.user

    visit group_events_path(member.group)

    answer = "##{ActionView::RecordIdentifier.dom_id(event)} > svg[aria-label='you said yes']"
    placed = find(answer).evaluate_script("[ this.getBoundingClientRect().left > this.parentElement.querySelector(':scope > div').getBoundingClientRect().right, this.getAttribute('class').includes('text-success') ]")
    expect(placed).to eq [ true, true ]
    expect(text_contrast(answer)).to be >= ContrastHelper::WCAG_NON_TEXT
  end

  # The event's status at 24px, the size Heroicons draws its solid set for, and the reader's answer at 20px, the size every other registration status takes outside the tally; the status is a quiet fact, so it takes the muted icon ink, which still has to clear 3:1.
  it "draws a row's status at 24px and its answer at 20px, the event's status in the muted icon ink" do
    member = create(:member, :owner)
    next_event_for(member)
    event = create(:event, group: member.group, creator: member, status: :confirmed, starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours)
    create(:registration, event:, member:, status: :yes)
    sign_in_as member.user

    visit group_events_path(member.group)

    status = "##{ActionView::RecordIdentifier.dom_id(event)} > svg:first-child"
    expect(find_by_id(ActionView::RecordIdentifier.dom_id(event)).evaluate_script("[ ...this.querySelectorAll(':scope > svg') ].map(icon => icon.getBoundingClientRect().width)")).to eq [ 24, 20 ]
    expect([ find(status)[:class].include?("text-icon-muted"), text_contrast(status) >= ContrastHelper::WCAG_NON_TEXT ]).to eq [ true, true ]
  end

  # WHY: #458 AC2. The + carries no text, so pressing it by name is what proves its accessible name reaches the browser.
  it "lands on the new event form from the +" do
    member = create(:member, :owner)
    sign_in_as member.user

    visit group_events_path(member.group)
    click_link "New event"

    expect(page).to have_current_path new_group_event_path(member.group)
  end

  # The hero card's Duplicate and Edit are a 32px box around a 20px glyph, and the + is drawn as their sibling.
  it "draws the + as a 32px box around a 20px glyph" do
    member = create(:member, :owner)
    sign_in_as member.user

    visit group_events_path(member.group)

    expect(find("a[aria-label='New event']").evaluate_script(<<~JS)).to eq [ 32, 32, 20 ]
      ((box, glyph) => [ box.width, box.height, glyph.width ])(this.getBoundingClientRect(), this.querySelector("svg").getBoundingClientRect())
    JS
    expect(page).to be_accessible
  end

  it "draws a row's pencil at 20px" do
    member = create(:member, :owner)
    next_event_for(member)
    event = create(:event, group: member.group, creator: member, status: :confirmed, starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours)
    sign_in_as member.user

    visit group_events_path(member.group)

    expect(find("##{ActionView::RecordIdentifier.dom_id(event)} a[aria-label^='Edit '] svg").evaluate_script("this.getBoundingClientRect().width")).to eq 20
  end

  # The roster's glyph gap, measured glyph to glyph rather than box to box, since the pencil's glyph sits inside a 32px button and the answer's stands bare.
  it "sets a row's pencil 20px from its answer" do
    member = create(:member, :owner)
    next_event_for(member)
    event = create(:event, group: member.group, creator: member, status: :confirmed, starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours)
    create(:registration, event:, member:, status: :yes)
    sign_in_as member.user

    visit group_events_path(member.group)

    expect(find_by_id(ActionView::RecordIdentifier.dom_id(event)).evaluate_script(<<~JS)).to eq 20
      Math.round(this.querySelector("a[aria-label^='Edit '] svg").getBoundingClientRect().left - this.querySelector(":scope > svg[aria-label^='you said']").getBoundingClientRect().right)
    JS
  end

  # WHY: #460 AC12. The tabs and the chips paint differently in each theme, and an inactive tab is where daisyUI's own dimming fell short of 4.5:1. #462 AC2: an owner's row carries To do too, so the pass waits for that tab before running.
  it "passes axe on the list with its tabs and chips, in organic" do
    member = create(:member, :owner)
    next_event_for(member)
    sign_in_as member.user
    prefer_colour_scheme :light

    visit group_events_path(member.group, category: %w[ rehearsal ])

    expect(page).to have_link("Clear all").and have_css("nav[aria-label='Event lists'] a", text: /\ATo do /).and be_accessible
  end

  it "passes axe on the list with its tabs and chips, in organic-dark" do
    member = create(:member, :owner)
    next_event_for(member)
    sign_in_as member.user
    prefer_colour_scheme :dark

    visit group_events_path(member.group, category: %w[ rehearsal ])

    expect(page).to have_link("Clear all").and have_css("nav[aria-label='Event lists'] a", text: /\ATo do /).and be_accessible
  end

  # WHY: GHI-502 AC1 and AC2. A member holding no role gets To do too, its count on the tab and the question on the row, and the open tab and the answer pills paint differently in each theme.
  it "passes axe on a member's To do with the question put to them, in organic" do
    member = create(:member, :active)
    create(:registration, member:, event: next_event_for(member), status: :response_requested)
    sign_in_as member.user
    prefer_colour_scheme :light

    visit group_events_path(member.group, scope: "to_do")

    expect(page).to have_css("nav[aria-label='Event lists'] a[aria-current=page]", text: "To do (1)").and have_text("Are you coming?").and be_accessible
  end

  it "passes axe on a member's To do with the question put to them, in organic-dark" do
    member = create(:member, :active)
    create(:registration, member:, event: next_event_for(member), status: :response_requested)
    sign_in_as member.user
    prefer_colour_scheme :dark

    visit group_events_path(member.group, scope: "to_do")

    expect(page).to have_css("nav[aria-label='Event lists'] a[aria-current=page]", text: "To do (1)").and have_text("Are you coming?").and be_accessible
  end

  # WHY: GHI-566 AC5. The line is plain text under the row's stretched link, so a press on one of its tags, the part farthest from the name, lands on the event with nothing unfolded. Pressed by its coordinates, because Cuprite refuses to click an element something else covers.
  it "lands on the event from a To do row's Who’s coming line" do
    member = create(:member, :active, :events_administrator)
    event = create(:event, group: member.group, creator: member, status: :unconfirmed, starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours)
    create(:registration, event:, member: create(:member, :active, group: member.group), status: :yes)
    sign_in_as member.user

    visit group_events_path(member.group, scope: "to_do")
    x, y = find("##{ActionView::RecordIdentifier.dom_id(event)} .list-col-wrap [aria-label='yes']").evaluate_script("(box => [ box.left + box.width / 2, box.top + box.height / 2 ])(this.getBoundingClientRect())")
    page.driver.browser.mouse.click(x:, y:)

    expect(page).to have_current_path group_event_path(member.group, event)
  end

  # WHY: GHI-527, on the owner's order. Tags that do not fit beside Who's coming? move under it together, as the answer buttons move under their question, rather than breaking one by one.
  it "keeps a To do row's Who’s coming tags on one line on a phone" do
    member = create(:member, :active, :events_administrator)
    event = create(:event, group: member.group, creator: member, status: :unconfirmed, starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours)
    create(:registration, event:, member: create(:member, :active, group: member.group), status: :yes)
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_events_path(member.group, scope: "to_do")

    tops = find_by_id(ActionView::RecordIdentifier.dom_id(event)).evaluate_script(<<~JS)
      [ ...this.querySelectorAll(".list-col-wrap > p svg[role=img]") ].map(tag => Math.round(tag.getBoundingClientRect().top))
    JS
    expect(tops.uniq.size).to eq 1
  end

  # WHY: GHI-527, on the owner's order. Where the five tags cannot share a line, the break falls between the answers and the places still waiting on one, never inside either. 320px, the narrowest phone width in common use, is where the tags stop fitting.
  it "breaks a To do row's Who’s coming tags between the answers and the rest on a narrow phone" do
    member = create(:member, :active, :events_administrator)
    event = create(:event, group: member.group, creator: member, status: :unconfirmed, starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours)
    create(:registration, event:, member: create(:member, :active, group: member.group), status: :yes)
    sign_in_as member.user
    resize_to [ 320, 640 ]

    visit group_events_path(member.group, scope: "to_do")

    tops = find_by_id(ActionView::RecordIdentifier.dom_id(event)).evaluate_script(<<~JS)
      [ ...this.querySelectorAll(".list-col-wrap > p svg[role=img]") ].map(tag => Math.round(tag.getBoundingClientRect().top))
    JS
    expect([ tops[0..2].uniq.size, tops[3..4].uniq.size, tops[2] < tops[3] ]).to eq [ 1, 1, true ]
  end

  # WHY: GHI-527 AC6. Where Yes, Maybe and No cannot share a line they take one each, never two and one; 320px is a phone width where they no longer fit.
  it "puts each answer button on its own line when the three do not fit" do
    member = create(:member, :active)
    event = create(:event, group: member.group, creator: member, status: :confirmed, starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours)
    create(:registration, event:, member:, status: :response_requested)
    sign_in_as member.user
    resize_to [ 320, 800 ]

    visit group_events_path(member.group, scope: "to_do")

    boxes = find_by_id(ActionView::RecordIdentifier.dom_id(event)).evaluate_script("[ ...this.querySelectorAll('form button') ].map(button => (box => [ Math.round(box.left), Math.round(box.top) ])(button.getBoundingClientRect()))")
    expect([ boxes.map(&:first).uniq.size, boxes.map(&:last).uniq.size ]).to eq [ 1, 3 ]
  end

  # WHY: GHI-527 AC6. `events/_response` stacks the three at a fixed 15.7rem, 251.2px, so buttons grown past that by a label or padding change would split two and one just above it; this keeps that width honest, and its number moves with that rule.
  it "keeps the three answer buttons within the width the stacking switches at" do
    member = create(:member, :active)
    event = create(:event, group: member.group, creator: member, status: :confirmed, starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours)
    create(:registration, event:, member:, status: :response_requested)
    sign_in_as member.user

    visit group_events_path(member.group, scope: "to_do")

    width = find_by_id(ActionView::RecordIdentifier.dom_id(event)).evaluate_script("this.querySelector('form').parentElement.getBoundingClientRect().width")
    expect(width).to be <= 251.2
  end

  # WHY: GHI-527 AC6. Where the three fit, they stay in one row.
  it "keeps the three answer buttons in one row on a phone where they fit" do
    member = create(:member, :active)
    event = create(:event, group: member.group, creator: member, status: :confirmed, starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours)
    create(:registration, event:, member:, status: :response_requested)
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_events_path(member.group, scope: "to_do")

    tops = find_by_id(ActionView::RecordIdentifier.dom_id(event)).evaluate_script("[ ...this.querySelectorAll('form button') ].map(button => Math.round(button.getBoundingClientRect().top))")
    expect(tops.uniq.size).to eq 1
  end

  # WHY: GHI-527. A row carrying both the line and the member's own question draws the line first, as the card does, and neither over the other.
  it "draws a To do row's Who’s coming line above its question" do
    member = create(:member, :owner)
    event = next_event_for(member)
    create(:registration, event:, member:, status: :response_requested)
    create(:registration, event:, member: create(:member, :active, group: member.group), status: :yes)
    sign_in_as member.user

    visit group_events_path(member.group, scope: "to_do")

    line_bottom, question_top = find_by_id(ActionView::RecordIdentifier.dom_id(event)).evaluate_script(<<~JS)
      [ this.querySelector(".list-col-wrap > p").getBoundingClientRect().bottom, this.querySelector("form").getBoundingClientRect().top ]
    JS
    expect(line_bottom).to be <= question_top
  end

  # WHY: GHI-527 AC1. The line's tags paint in each theme's status inks, which only a browser composites.
  it "passes axe on an administrator's To do with its Who’s coming lines, in organic" do
    member = create(:member, :active, :administrator)
    create(:registration, event: create(:event, group: member.group, creator: member, status: :unconfirmed, starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours), member: create(:member, :active, group: member.group), status: :no)
    sign_in_as member.user
    prefer_colour_scheme :light

    visit group_events_path(member.group, scope: "to_do")

    expect(page).to have_css(".list-col-wrap > p", text: "Who’s coming?").and be_accessible
  end

  it "passes axe on an administrator's To do with its Who’s coming lines, in organic-dark" do
    member = create(:member, :active, :administrator)
    create(:registration, event: create(:event, group: member.group, creator: member, status: :unconfirmed, starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours), member: create(:member, :active, group: member.group), status: :no)
    sign_in_as member.user
    prefer_colour_scheme :dark

    visit group_events_path(member.group, scope: "to_do")

    expect(page).to have_css(".list-col-wrap > p", text: "Who’s coming?").and be_accessible
  end

  # WHY: #460 AC12. The sheet is only in the accessibility tree while it is open, which only a browser can make it, and its picks paint differently in each theme.
  it "passes axe with the filter sheet open, in organic" do
    member = create(:member, :owner)
    next_event_for(member)
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE
    prefer_colour_scheme :light

    visit group_events_path(member.group)
    click_button "Filter events"

    expect(page).to have_css("dialog#event_filter_dialog[open]").and be_accessible
  end

  it "passes axe with the filter sheet open, in organic-dark" do
    member = create(:member, :owner)
    next_event_for(member)
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE
    prefer_colour_scheme :dark

    visit group_events_path(member.group)
    click_button "Filter events"

    expect(page).to have_css("dialog#event_filter_dialog[open]").and be_accessible
  end

  # WHY: #460 AC4. Answering a row in place redraws the count, so the count Back shows has to be that one, not the count the page first loaded with.
  it "keeps a count redrawn by answering in place when the list is left and come back to" do
    member = create(:member, :owner)
    create(:registration, member:, status: :response_requested, event: next_event_for(member))
    sign_in_as member.user

    visit group_events_path(member.group, answer: %w[ not_answered ])
    click_button "Maybe"
    expect(page).to have_text "No events match these filters."
    leave_for_a_new_event_and_come_back(member.group)

    expect(page).to have_button "Show 0 events", visible: :all
  end

  # WHY: #460 AC4. A pick left in the closed sheet must not decide the count Back shows once answering in place has redrawn it.
  it "keeps a count redrawn by answering in place with a pick left in the closed sheet" do
    member = create(:member, :owner)
    create(:registration, member:, status: :response_requested, event: next_event_for(member))
    sign_in_as member.user

    visit group_events_path(member.group, answer: %w[ not_answered ])
    pick_in_sheet "Gig"
    within("#event_filter_dialog") { click_button "Close" }
    click_button "Maybe"
    expect(page).to have_text "No events match these filters."
    leave_for_a_new_event_and_come_back(member.group)

    expect(page).to have_button "Show 0 events", visible: :all
  end

  # WHY: option C on the owner's options page: a line across the tab row, and the open tab's underline in the primary colour sitting on it.
  it "underlines the open tab in the primary colour on a line across the tab row" do
    member = create(:member, :owner)
    sign_in_as member.user

    visit group_events_path(member.group)

    tabs = page.evaluate_script(%((() => { const nav = document.querySelector("nav[aria-label='Event lists']"), tab = nav.querySelector("[aria-current=page]"), ink = document.createElement("span"); ink.className = "text-primary"; nav.append(ink); const line = getComputedStyle(nav), under = getComputedStyle(tab); return [ line.boxShadow.endsWith("0px -1px 0px 0px inset"), under.borderBottomWidth, under.borderBottomColor == getComputedStyle(ink).color, tab.getBoundingClientRect().bottom == nav.getBoundingClientRect().bottom ] })()))
    expect(tabs).to eq [ true, "2px", true, true ]
  end

  # WHY: the owner's pick on #471: the ✕ centred in the chip, and the label lifted so its baseline sits on the ✕'s visual bottom, where its strokes' round caps are centred, 11.28 of the glyph's 16 units, in a chip that keeps its 28px tap target.
  it "sets each chip's label on the bottom edge of its centred ✕" do
    member = create(:member, :owner)
    sign_in_as member.user

    visit group_events_path(member.group, category: %w[ rehearsal ], answer: %w[ not_answered ])

    chips = page.evaluate_script(%(Array.from(document.querySelectorAll("a[aria-label^='Remove ']")).map(link => { const label = link.querySelector("span"), probe = document.createElement("span"); probe.style.display = "inline-block"; label.append(probe); const baseline = probe.getBoundingClientRect().bottom, chip = link.getBoundingClientRect(), icon = link.querySelector("svg").getBoundingClientRect(); probe.remove(); return [ Math.abs(icon.top + icon.height / 2 - (chip.top + chip.height / 2)) <= 0.1, Math.abs(icon.top + icon.height * 11.28 / 16 - baseline) <= 0.1, chip.height ] })))
    expect(chips).to eq [ [ true, true, 28 ], [ true, true, 28 ] ]
  end

  # WHY: daisyUI's list draws its divider under every row but the last; the list closes on that same line, and the tabs' line opens it.
  it "draws the rows' divider under the last row too" do
    member = create(:member, :owner)
    2.times { next_event_for(member) }
    sign_in_as member.user

    visit group_events_path(member.group)

    lines = page.evaluate_script(%(Array.from(document.querySelectorAll("#events .list-row")).flatMap((row, index) => { const line = (part, side) => { const s = getComputedStyle(row, part); return [ s.getPropertyValue(`border-${side}-width`), s.getPropertyValue(`border-${side}-style`), s.getPropertyValue(`border-${side}-color`), s.left, s.right ].join(" ") }; return [ line("::after", "bottom") ] })))
    expect([ lines.size, lines.uniq, lines.first ]).to match [ 2, [ lines.first ], start_with("1px solid") ]
  end

  # WHY: #460 AC9. Back shows the sheet as applied, so picks left unapplied never come back in it, disagreeing with the list and the chips under it.
  it "drops the sheet's unapplied picks when the list is left and come back to" do
    member = create(:member, :owner)
    next_event_for(member)
    sign_in_as member.user

    visit group_events_path(member.group)
    pick_in_sheet "Gig"
    expect(page).to have_button "Show 0 events"
    within("#event_filter_dialog") { click_button "Close" }
    leave_for_a_new_event_and_come_back(member.group)
    click_button "Filter events"

    expect(page).to have_button("Show 1 event").and have_no_css("#event_filter_dialog input:checked")
  end

  # WHY: #460 AC4. The count is fetched as the picks change, so only a browser sees it follow them.
  it "counts the events the sheet's picks would show as they change, then applies them" do
    member = create(:member, :owner)
    next_event_for(member)
    create(:event, :from_the_future, group: member.group, creator: member, name: "Advent concert", category: :gig, status: :confirmed)
    sign_in_as member.user

    visit group_events_path(member.group)
    pick_in_sheet "Gig"

    expect(page).to have_button "Show 1 event"
    click_button "Show 1 event"
    expect(page).to have_text("Advent concert").and have_no_text("Tuesday rehearsal")
    expect(page).to have_link "Remove Gig"
  end

  # WHY: #460 AC6. A chip links the list with everything else still on, so only its own filter goes.
  it "removes one filter with its chip, leaving the others on" do
    member = create(:member, :owner)
    next_event_for(member)
    sign_in_as member.user

    visit group_events_path(member.group)
    pick_in_sheet "Rehearsal", "Not answered"
    click_button "Show 0 events"
    click_link "Remove Rehearsal"

    expect(page).to have_no_link("Remove Rehearsal").and have_link("Remove Not answered")
  end

  # WHY: #460 AC8. Clear all unticks the sheet's picks, not the list's, and the count follows; applying it leaves the tab as it is.
  it "clears every pick in the sheet on Clear all, keeping the tab" do
    member = create(:member, :owner)
    past_event_for(member)
    sign_in_as member.user

    visit group_events_path(member.group, scope: "past")
    pick_in_sheet "Rehearsal"
    expect(page).to have_button "Show 0 events"
    click_button "Clear all"
    expect(find_by_id("event_filter_dialog").evaluate_script("this.querySelectorAll('input:checked').length")).to eq 0
    click_button "Show 1 event"

    expect(page).to have_current_path(group_events_path(member.group, scope: "past")).and have_text("Spring concert")
  end

  # WHY: #460 AC9. The tab and the sheet's picks travel in the URL, so picks applied on a tab stay on it; that a plain visit then opens on Upcoming with nothing on is the request spec's.
  it "applies the sheet's picks through the URL, on the open tab" do
    member = create(:member, :owner)
    past_event_for(member)
    sign_in_as member.user

    visit group_events_path(member.group)
    click_link "Past"
    pick_in_sheet "Other"
    click_button "Show 1 event"

    expect(page).to have_current_path("#{group_events_path(member.group)}?scope=past&category%5B%5D=other").and have_text("Spring concert")
  end

  # WHY: #460 AC7. Muted while nothing hides events from the list picked, primary once a filter does, and either way clearing 3:1 as an icon must.
  it "paints the funnel muted with no filter on and primary with one" do
    member = create(:member, :owner)
    next_event_for(member)
    sign_in_as member.user

    visit group_events_path(member.group)
    muted = funnel_ink("text-icon-muted")
    pick_in_sheet "Rehearsal"
    click_button "Show 1 event"
    expect(page).to have_link "Remove Rehearsal"

    expect([ muted, funnel_ink("text-primary") ]).to eq [ [ true, true ], [ true, true ] ]
  end

  # WHY: #460 AC4. A count whose response is the sign-in page has no frame to swap in, so the sheet follows it rather than replacing "Show N events" with "Content missing".
  it "follows a lapsed session to sign-in from the sheet's count" do
    member = create(:member, :owner)
    sign_in_as member.user

    visit group_events_path(member.group)
    click_button "Filter events"
    member.user.sessions.destroy_all
    find_by_id("event_filter_dialog").find("input[aria-label='Gig']").click

    expect(page).to have_current_path new_session_path, ignore_query: true
  end

  # WHY: #460 AC2. Side by side while both fit, Clear all on the left; once they do not, "Show N events" goes first, full width, and Clear all under it.
  it "stacks the sheet's buttons Show first once they no longer fit side by side" do
    member = create(:member, :owner)
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_events_path(member.group)
    click_button "Filter events"
    clear, show = sheet_buttons
    resize_to [ 260, 700 ]
    narrow_clear, narrow_show = sheet_buttons

    expect([ clear.top == show.top && clear.left < show.left, narrow_show.top < narrow_clear.top ]).to eq [ true, true ]
  end

  # WHY: #484 AC12 and AC13. The browser's accessibility tree names each tab with what its count counts, while the tab shows the count alone; an owner's row carries To do third, after Past, "(0)" included, per #462 AC2 and AC8.
  it "names each tab with what its count counts, showing the count alone" do
    member = create(:member, :owner)
    next_event_for(member)
    sign_in_as member.user

    visit group_events_path(member.group)

    expect(tab_names([ "Upcoming", "Past", "To do", "Canceled" ])).to eq [ "Upcoming (1 event)", "Past (0 events)", "To do (0 events)", "Canceled (0 events)" ]
    expect(page.all("nav[aria-label='Event lists'] a").map(&:text)).to eq [ "Upcoming (1)", "Past (0)", "To do (0)", "Canceled (0)" ]
  end

  # A Turbo visit away and Back, the way a member leaves the list and returns, where a `visit` would be a full page load.
  def leave_for_a_new_event_and_come_back(group)
    click_link "New event"
    expect(page).to have_current_path new_group_event_path(group)
    go_back
  end

  # The other list needs something on it, and only its name is read: a concert that ended a week
  # ago is past by `ends_at` as well as by `starts_at`, which is the column `Event.past` reads.
  def past_event_for(member)
    create(:event,
      group: member.group,
      creator: member,
      name: "Spring concert",
      status: :concluded,
      starts_at: 9.days.ago,
      ends_at: 9.days.ago + 2.hours)
  end

  # An upcoming event for the list to draw, with a fixed name, place and hour rather than the factory's random ones, and `status:` named because the factory leaves it `unconfirmed`.
  def next_event_for(member)
    create(:event,
      group: member.group,
      creator: member,
      name: "Tuesday rehearsal",
      category: :rehearsal,
      status: :confirmed,
      address: create(:address, name: "Community Hall"),
      starts_at: 2.days.from_now.change(hour: 19),
      ends_at: 2.days.from_now.change(hour: 21))
  end
end
