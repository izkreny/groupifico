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

  # WHY: GHI-562 AC1. Chrome on Android sends no click after a long press, so a row's answer is saved at the long press itself.
  it "answers a row held past a long press in place" do
    member = create(:member, :owner)
    next_event_for(member)
    event = create(:event, group: member.group, creator: member, status: :confirmed, starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours)
    create(:registration, event:, member:, status: :response_requested)
    sign_in_as member.user

    visit group_events_path(member.group)
    long_press(find("##{ActionView::RecordIdentifier.dom_id(event)}").find_button("Maybe"))

    expect(page).to have_css "##{ActionView::RecordIdentifier.dom_id(event)} > svg[aria-label='you said maybe']"
    expect(page).to have_current_path group_events_path(member.group)
  end

  # WHY: #508 AC2. The status icon is no control, so pressing it is pressing the row. Pressed by its coordinates, because Cuprite refuses to click an element something else covers, and being covered by the name's link is the point.
  it "lands on an event's screen from anywhere on its row" do
    member = create(:member, :owner)
    event = next_event_for(member)
    sign_in_as member.user

    visit group_events_path(member.group)
    x, y = settled.find("##{ActionView::RecordIdentifier.dom_id(event)} > svg").evaluate_script("(box => [ box.left + box.width / 2, box.top + box.height / 2 ])(this.getBoundingClientRect())")
    page.driver.browser.mouse.click(x:, y:)

    expect(page).to have_current_path group_event_path(member.group, event)
  end

  # WHY: GHI-566 AC1. The place is plain text under the name's stretched link, so a press on it is a press on the row.
  it "lands on an event's screen from its row's place" do
    member = create(:member, :owner)
    event = next_event_for(member)
    sign_in_as member.user

    visit group_events_path(member.group)
    x, y = settled.find("##{ActionView::RecordIdentifier.dom_id(event)} div.min-w-0 [title='Community Hall']").evaluate_script("(box => [ box.left + box.width / 2, box.top + box.height / 2 ])(this.getBoundingClientRect())")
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

    topmost = settled.find_by_id(ActionView::RecordIdentifier.dom_id(event)).evaluate_script(<<~JS)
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

    lefts = settled.find_by_id(ActionView::RecordIdentifier.dom_id(registration.event)).evaluate_script(<<~JS)
      [ this.querySelector(":scope > div:not(.list-col-wrap)"), this.querySelector(":scope > .list-col-wrap") ].map(cell => Math.round(cell.getBoundingClientRect().left))
    JS
    expect(lefts.first).to eq lefts.last
  end

  it "centres a row's status icon on its name and meta line" do
    member = create(:member, :owner)
    event = past_event_for(member)
    sign_in_as member.user

    visit group_events_path(member.group, scope: "past")

    middles = settled.find_by_id(ActionView::RecordIdentifier.dom_id(event)).evaluate_script(<<~JS)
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
    placed = settled.find(answer).evaluate_script("[ this.getBoundingClientRect().left > this.parentElement.querySelector(':scope > div').getBoundingClientRect().right, this.getAttribute('class').includes('text-success') ]")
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
    expect(settled.find_by_id(ActionView::RecordIdentifier.dom_id(event)).evaluate_script("[ ...this.querySelectorAll(':scope > svg') ].map(icon => icon.getBoundingClientRect().width)")).to eq [ 24, 20 ]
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

    expect(settled.find("a[aria-label='New event']").evaluate_script(<<~JS)).to eq [ 32, 32, 20 ]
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

    expect(settled.find("##{ActionView::RecordIdentifier.dom_id(event)} a[aria-label^='Edit '] svg").evaluate_script("this.getBoundingClientRect().width")).to eq 20
  end

  # The roster's glyph gap, measured glyph to glyph rather than box to box, since the pencil's glyph sits inside a 32px button and the answer's stands bare.
  it "sets a row's pencil 20px from its answer" do
    member = create(:member, :owner)
    next_event_for(member)
    event = create(:event, group: member.group, creator: member, status: :confirmed, starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours)
    create(:registration, event:, member:, status: :yes)
    sign_in_as member.user

    visit group_events_path(member.group)

    expect(settled.find_by_id(ActionView::RecordIdentifier.dom_id(event)).evaluate_script(<<~JS)).to eq 20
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
    x, y = settled.find("##{ActionView::RecordIdentifier.dom_id(event)} .list-col-wrap [aria-label='yes']").evaluate_script("(box => [ box.left + box.width / 2, box.top + box.height / 2 ])(this.getBoundingClientRect())")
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

    tops = settled.find_by_id(ActionView::RecordIdentifier.dom_id(event)).evaluate_script(<<~JS)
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

    tops = settled.find_by_id(ActionView::RecordIdentifier.dom_id(event)).evaluate_script(<<~JS)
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

    boxes = settled.find_by_id(ActionView::RecordIdentifier.dom_id(event)).evaluate_script("[ ...this.querySelectorAll('form button') ].map(button => (box => [ Math.round(box.left), Math.round(box.top) ])(button.getBoundingClientRect()))")
    expect([ boxes.map(&:first).uniq.size, boxes.map(&:last).uniq.size ]).to eq [ 1, 3 ]
  end

  # WHY: GHI-527 AC6. `events/_response` stacks the three at a fixed 15.7rem, 251.2px, so buttons grown past that by a label or padding change would split two and one just above it; this keeps that width honest, and its number moves with that rule.
  it "keeps the three answer buttons within the width the stacking switches at" do
    member = create(:member, :active)
    event = create(:event, group: member.group, creator: member, status: :confirmed, starts_at: 9.days.from_now, ends_at: 9.days.from_now + 2.hours)
    create(:registration, event:, member:, status: :response_requested)
    sign_in_as member.user

    visit group_events_path(member.group, scope: "to_do")

    width = settled.find_by_id(ActionView::RecordIdentifier.dom_id(event)).evaluate_script("this.querySelector('form').parentElement.getBoundingClientRect().width")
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

    tops = settled.find_by_id(ActionView::RecordIdentifier.dom_id(event)).evaluate_script("[ ...this.querySelectorAll('form button') ].map(button => Math.round(button.getBoundingClientRect().top))")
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

    line_bottom, question_top = settled.find_by_id(ActionView::RecordIdentifier.dom_id(event)).evaluate_script(<<~JS)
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

  # WHY: #460 AC12 and #495 AC5. The sheet is only in the accessibility tree while it is open, which only a browser can make it, and its picks paint differently in each theme. Its owner created the event listed, so the sheet carries "Created by me" too.
  it "passes axe with the filter sheet open, in organic" do
    member = create(:member, :owner)
    next_event_for(member)
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE
    prefer_colour_scheme :light

    visit group_events_path(member.group)
    open_sheet { click_button "Filter events" }

    expect(page).to have_css("dialog#event_filter_dialog[open] input[aria-label='Created by me']").and be_accessible
  end

  it "passes axe with the filter sheet open, in organic-dark" do
    member = create(:member, :owner)
    next_event_for(member)
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE
    prefer_colour_scheme :dark

    visit group_events_path(member.group)
    open_sheet { click_button "Filter events" }

    expect(page).to have_css("dialog#event_filter_dialog[open] input[aria-label='Created by me']").and be_accessible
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

    tabs = measure(%((() => { const nav = document.querySelector("nav[aria-label='Event lists']"), tab = nav.querySelector("[aria-current=page]"), ink = document.createElement("span"); ink.className = "text-primary"; nav.append(ink); const line = getComputedStyle(nav), under = getComputedStyle(tab); return [ line.boxShadow.endsWith("0px -1px 0px 0px inset"), under.borderBottomWidth, under.borderBottomColor == getComputedStyle(ink).color, tab.getBoundingClientRect().bottom == nav.getBoundingClientRect().bottom ] })()))
    expect(tabs).to eq [ true, "2px", true, true ]
  end

  # WHY: the owner's pick on #471: the ✕ centred in the chip, and the label lifted so its baseline sits on the ✕'s visual bottom, where its strokes' round caps are centred, 11.28 of the glyph's 16 units, in a chip that keeps its 28px tap target.
  it "sets each chip's label on the bottom edge of its centred ✕" do
    member = create(:member, :owner)
    sign_in_as member.user

    visit group_events_path(member.group, category: %w[ rehearsal ], answer: %w[ not_answered ])

    chips = measure(%(Array.from(document.querySelectorAll("a[aria-label^='Remove ']")).map(link => { const label = link.querySelector("span"), probe = document.createElement("span"); probe.style.display = "inline-block"; label.append(probe); const baseline = probe.getBoundingClientRect().bottom, chip = link.getBoundingClientRect(), icon = link.querySelector("svg").getBoundingClientRect(); probe.remove(); return [ Math.abs(icon.top + icon.height / 2 - (chip.top + chip.height / 2)) <= 0.1, Math.abs(icon.top + icon.height * 11.28 / 16 - baseline) <= 0.1, chip.height ] })))
    expect(chips).to eq [ [ true, true, 28 ], [ true, true, 28 ] ]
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
    open_sheet { click_button "Filter events" }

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
    open_sheet { click_button "Filter events" }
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
    open_sheet { click_button "Filter events" }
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

  # WHY: GHI-608 AC2. "Load more" appends the next events below the ones shown, in the same list, and goes once the last is shown.
  it "appends the next events to the list and drops Load more once the last is shown" do
    member = create(:member, :active)
    upcoming_days(member, 1..15)
    sign_in_as member.user

    visit group_events_path(member.group)
    click_link "Load more"

    expect(page).to have_css("#events_list > li", count: 15)
    expect([ row_names, page.has_no_link?("Load more") ]).to eq [ (1..15).map { "Day #{it}" }, true ]
  end

  # WHY: GHI-608 AC3. Answering on To do takes an event off it at once, and the next page still starts after the last event shown rather than 10 rows down.
  it "skips no event on To do when events answered there leave it before Load more" do
    member = create(:member, :active)
    days = upcoming_days(member, 1..15, asked: true)
    sign_in_as member.user

    visit group_events_path(member.group, scope: "to_do")
    answer_yes days[0]
    answer_yes days[1]
    answer_yes days[2]
    click_link "Load more"

    expect(page).to have_css("#events_list > li", count: 12)
    expect(row_names).to eq (4..15).map { "Day #{it}" }
  end

  # WHY: GHI-608 AC3. "Not answered" drops an answered event from any tab, Upcoming included.
  it "skips no event on Upcoming with Not answered on when events answered there leave it before Load more" do
    member = create(:member, :active)
    days = upcoming_days(member, 1..15, asked: true)
    sign_in_as member.user

    visit group_events_path(member.group, answer: %w[ not_answered ])
    answer_yes days[0]
    answer_yes days[1]
    answer_yes days[2]
    click_link "Load more"

    expect(page).to have_css("#events_list > li", count: 12)
    expect(row_names).to eq (4..15).map { "Day #{it}" }
  end

  # WHY: GHI-608 AC3. The cursor is a position, so answering the last event of the first page after "Load more" keeps every other loaded row through the refresh that follows.
  it "keeps every loaded event on To do when the event the cursor names is answered after Load more" do
    member = create(:member, :active)
    days = upcoming_days(member, 1..15, asked: true)
    sign_in_as member.user

    visit group_events_path(member.group, scope: "to_do")
    click_link "Load more"
    expect(page).to have_css("#events_list > li", count: 15)
    answer_yes days[9]

    expect(page).to have_css("#events_list > li", count: 14)
    expect(row_names).to eq ((1..9).to_a + (11..15).to_a).map { "Day #{it}" }
  end

  # WHY: GHI-608 AC5. "Load more" leaves its cursor in the URL, so a reload draws the rows the reader had loaded.
  it "keeps the loaded events through a reload" do
    member = create(:member, :active)
    upcoming_days(member, 1..25)
    sign_in_as member.user

    visit group_events_path(member.group)
    click_link "Load more"
    expect(page).to have_css("#events_list > li", count: 20)
    refresh

    expect(page).to have_css("#events_list > li", count: 20)
    expect(page).to have_link "Load more"
  end

  # WHY: GHI-608 AC5. Back from an event lands on the list as it was loaded, the page being exempt from Turbo's cache and drawn again from its URL.
  it "keeps the loaded events on Back from an event" do
    member = create(:member, :active)
    days = upcoming_days(member, 1..25)
    sign_in_as member.user

    visit group_events_path(member.group)
    click_link "Load more"
    click_link "Day 15"
    expect(page).to have_current_path group_event_path(member.group, days[14])
    go_back

    expect(page).to have_css("#events_list > li", count: 20)
  end

  # WHY: GHI-608 N3. Turbo merges the head of the page "Load more" promotes into history, dropping what it lacks and swapping what differs, so the list's title and its exemption from Turbo's cache stand only while that page carries them too.
  it "keeps the list's title and its exemption from Turbo's cache after Load more" do
    member = create(:member, :active)
    upcoming_days(member, 1..25)
    sign_in_as member.user

    visit group_events_path(member.group)
    title = page.title
    click_link "Load more"

    expect(page).to have_css("#events_list > li", count: 20)
    expect(page).to have_title(title, exact: true).and have_css("meta[name='turbo-cache-control'][content='no-cache']", visible: :hidden)
  end

  # WHY: GHI-608 AC5. Turbo restores a history entry's scroll only while every frame page promoted into history carries the page's tracked head; one without it marks the page reloaded for good, and Back lands at the top. Back goes once the event page has settled, because Turbo records that page's scroll to the top from a scroll event a frame after it renders, and a Back sent sooner let it write 0 into the list's own entry.
  it "returns to the same scroll position on Back after Load more" do
    member = create(:member, :active)
    days = upcoming_days(member, 1..25)
    sign_in_as member.user

    visit group_events_path(member.group)
    click_link "Load more"
    hold_scroll_on "Day 15", list: group_events_path(member.group)
    click_link "Day 15"
    expect(page).to have_current_path group_event_path(member.group, days[14])
    settled.go_back

    expect(page).to have_css("body[data-scroll-drift='0']")
  end

  # WHY: GHI-676 AC1. The chevron makes an advance visit, which Turbo scrolls to the top, so the list's URL brings back the tab, the filter and the loaded rows, and the position comes back by hand.
  it "returns the chevron to the list's tab, filter and loaded events at the same scroll position" do
    member = create(:member, :active)
    days = upcoming_days(member, 1..25, asked: true)
    sign_in_as member.user

    visit group_events_path(member.group, scope: "to_do", category: [ "other" ])
    settled.click_link "Load more"
    expect(page).to have_css("#events_list > li", count: 20)
    left = open_from_the_list "Day 15", list: group_events_path(member.group)
    expect(page).to have_current_path group_event_path(member.group, days[14])
    settled.click_link "Back"

    expect(page).to have_current_path(left, url: true).and have_css("#events_list > li", count: 20).and have_css("body[data-scroll-drift='0']")
  end

  # WHY: GHI-608 AC7. While a page loads the link stays focusable, says it is busy, shows its spinner and starts no second load, so the page's request is held and never answered. daisyUI already takes pointer events off a busy button, so the second press is Enter on the link still focused.
  it "marks Load more busy with a spinner while its page loads, and ignores a second press" do
    member = create(:member, :active)
    upcoming_days(member, 1..25)
    sign_in_as member.user

    visit group_events_path(member.group)
    hold_next_pages
    click_link "Load more"
    expect(page).to have_css("a[aria-disabled=true] .loading-spinner", visible: :visible)
    find_link("Load more").send_keys(:enter)

    expect(page.evaluate_script(%([ window.heldPages.length, document.querySelector("a[aria-disabled=true]").tabIndex ]))).to eq [ 1, 0 ]
  end

  # WHY: GHI-608 AC7. A load that never reaches the server leaves no page loading, so the link drops its busy mark and the next press loads.
  it "frees Load more for another press when its page fails to load" do
    member = create(:member, :active)
    upcoming_days(member, 1..25)
    sign_in_as member.user

    visit group_events_path(member.group)
    fail_the_next_page_once
    click_link "Load more"
    expect(page).to have_css("a.btn:not([aria-disabled])", text: "Load more")
    click_link "Load more"

    expect(page).to have_css("#events_list > li", count: 20)
  end

  # WHY: GHI-608 AC7. A Ctrl-click opens the next page somewhere else and loads nothing here, so the link is not marked busy by it.
  it "leaves Load more free after a Ctrl-click" do
    member = create(:member, :active)
    upcoming_days(member, 1..25)
    sign_in_as member.user

    visit group_events_path(member.group)
    find_link("Load more").click(:control)

    expect(find_link("Load more")[:"aria-disabled"]).to be_nil
  end

  # WHY: GHI-608 AC7. The link pressed is gone once its page loads, so focus lands on the first new row's name, and the status region says what loaded.
  it "moves focus to the first new event's name and says what loaded" do
    member = create(:member, :active)
    upcoming_days(member, 1..15)
    sign_in_as member.user

    visit group_events_path(member.group)
    click_link "Load more"

    expect(page).to have_css("#events_status", text: "5 more events loaded", visible: :all)
    expect(page.evaluate_script("document.activeElement.textContent")).to eq "Day 11"
  end

  # WHY: GHI-608 AC7. The appended rows, the next link and the status region pass axe, in each theme.
  it "passes axe after Load more, in organic" do
    member = create(:member, :active)
    upcoming_days(member, 1..25)
    sign_in_as member.user
    prefer_colour_scheme :light

    visit group_events_path(member.group)
    click_link "Load more"

    expect(page).to have_css("#events_list > li", count: 20).and be_accessible
  end

  it "passes axe after Load more, in organic-dark" do
    member = create(:member, :active)
    upcoming_days(member, 1..25)
    sign_in_as member.user
    prefer_colour_scheme :dark

    visit group_events_path(member.group)
    click_link "Load more"

    expect(page).to have_css("#events_list > li", count: 20).and be_accessible
  end

  # Events on fixed days ahead, named by their day, so a page's rows read in order; `asked:` puts the member's question under each.
  def upcoming_days(member, days, asked: false)
    days.map do |day|
      create(:event, group: member.group, creator: member, name: "Day #{day}", status: :confirmed, starts_at: Time.utc(2030, 1, day, 18), ends_at: Time.utc(2030, 1, day, 19)).tap do |event|
        create(:registration, event:, member:, status: :response_requested) if asked
      end
    end
  end

  def row_names = all("#events_list > li div.min-w-0 > a").map(&:text)

  # Answered in place, and waited for until the refresh has taken the row off the list.
  def answer_yes(event)
    within("##{ActionView::RecordIdentifier.dom_id(event)}") { click_button "Yes" }
    expect(page).to have_no_css "##{ActionView::RecordIdentifier.dom_id(event)}"
  end

  # WHY: every fetch for a next page is held in the page, never answered, and counted in `window.heldPages`. It is held at the browser's network boundary because Cuprite continues an intercepted request itself; Turbo fetches through the global `fetch`, so wrapping it holds the frame's request.
  def hold_next_pages
    page.execute_script(%(window.heldPages = []; const fetch = window.fetch; window.fetch = (input, init) => String(input.url || input).includes("after=") ? new Promise(() => window.heldPages.push(input)) : fetch(input, init)))
  end

  # WHY: the first fetch for a next page fails as a dropped connection does, before any response, and every fetch after it goes through.
  def fail_the_next_page_once
    page.execute_script(%(const fetch = window.fetch; let failed = false; window.fetch = (input, init) => !failed && String(input.url || input).includes("after=") ? (failed = true, Promise.reject(new TypeError("Failed to fetch"))) : fetch(input, init)))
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
