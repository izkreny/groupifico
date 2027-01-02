require "rails_helper"

# One file for the three screens, because new, duplicate and edit render one `events/_form` and
# differ only in what surrounds it.
#
# Only what a browser adds. Which fields the form draws and in what words, which address is
# picked, who is offered a place's pencil and Delete, what a refused save keeps and what the duplicate
# note says are all `spec/requests/events_spec.rb`'s assertions, and per the duplication rule in
# `.agents/testing.md` none of them comes back here. What is left: that the status icons paint as
# one control whose picked segment names itself, that New address unfolds its fields, that filling the list and marking who is on it land their save, and that a place's pencil, Cancel and Delete land where they say.
RSpec.describe "The event form", type: :system do
  include ActionView::RecordIdentifier

  it "paints the new event screen in light, with no accessibility violations" do
    actor = create(:member, :active, :events_administrator)
    sign_in_as actor.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit new_group_event_path(actor.group)

    expect(rendered_colour_scheme).to eq "light"
    expect(page).to paint ".join label.btn:has(input:checked)"
    expect(page).to paint ".join input.btn:checked"
    expect(page).to be_accessible
  end

  it "paints the new event screen in dark, with no accessibility violations" do
    actor = create(:member, :active, :events_administrator)
    sign_in_as actor.user
    prefer_colour_scheme :dark
    resize_to ViewportHelper::MOBILE

    visit new_group_event_path(actor.group)

    expect(rendered_colour_scheme).to eq "dark"
    expect(page).to paint ".join label.btn:has(input:checked)"
    expect(page).to paint ".join input.btn:checked"
    expect(page).to be_accessible
  end

  # A saved address is what draws a Where row, its checked radio and its pencil, and no
  # factory gives an event one, so these are the audits that reach the picker's rows.
  it "has no accessibility violations on the edit screen with a saved address, in light" do
    actor = create(:member, :active, :events_administrator)
    event = create(:event, group: actor.group, address: create(:address, name: "Studio B"))
    sign_in_as actor.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit edit_group_event_path(event.group, event)

    expect(rendered_colour_scheme).to eq "light"
    expect(page).to have_link "Edit place"
    expect(page).to be_accessible
  end

  it "has no accessibility violations on the edit screen with a saved address, in dark" do
    actor = create(:member, :active, :events_administrator)
    event = create(:event, group: actor.group, address: create(:address, name: "Studio B"))
    sign_in_as actor.user
    prefer_colour_scheme :dark
    resize_to ViewportHelper::MOBILE

    visit edit_group_event_path(event.group, event)

    expect(rendered_colour_scheme).to eq "dark"
    expect(page).to have_link "Edit place"
    expect(page).to be_accessible
  end

  # daisyUI colours a checked radio drawn as a button, and the icon segment is a label around a
  # hidden radio, so its colour is carried up by `has-checked:` alone. `paint` cannot see it go
  # missing: an unpicked segment paints too, only in the base colour. The category control is
  # daisyUI's own radio button, so it is the colour a picked segment has to match.
  it "colours the picked status segment the way daisyUI colours the picked category" do
    actor = create(:member, :active, :events_administrator)
    sign_in_as actor.user

    visit new_group_event_path(actor.group)
    colours = page.evaluate_script(<<~JAVASCRIPT)
      [ ".join label.btn:has(input:checked)", ".join input.btn:checked", ".join label.btn:has(input:not(:checked))" ]
        .map(selector => getComputedStyle(document.querySelector(selector)).backgroundColor)
    JAVASCRIPT

    expect(colours[0]).to eq colours[1]
    expect(colours[0]).not_to eq colours[2]
  end

  it "keeps the new event screen inside a phone's width" do
    actor = create(:member, :active, :events_administrator)
    sign_in_as actor.user
    resize_to ViewportHelper::MOBILE

    visit new_group_event_path(actor.group)

    expect(page).to have_css "#event_ends_at_hint"
    expect(horizontal_overflow).to eq 0
  end

  # WHY: #368; the forms draw a member's name in the manager select, and the edit form in its folded list too, whose collapse clips rather than scrolls, so a row's own end is what is measured; a place's name is in the Where rows; the selects' own boxes trim while the list and the rows wrap.
  it "keeps the new event screen inside a phone's width with a long one-word member and place name" do
    owner = create(:member, :active, :owner)
    create(:member, :active, group: owner.group, user: create(:user, first_name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious", last_name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious"))
    create(:event, group: owner.group, creator: owner, address: create(:address, name: "SimpsoncalifragilisticexpialaciousannoyedgruntciousSimpsoncalifragilisticexpialaciousannoyedgruntcious"))
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit new_group_event_path(owner.group)

    expect(page).to have_text "Simpsoncalifragilisticexpialaciousannoyedgruntcious Simpsoncalifragilisticexpialaciousannoyedgruntcious"
    expect(horizontal_overflow).to eq 0
  end

  it "keeps the new event screen inside a phone's width with a long multi-word member and place name" do
    owner = create(:member, :active, :owner)
    create(:member, :active, group: owner.group, user: create(:user, first_name: "Maximilian Bartholomew Featherstonehaugh", last_name: "Montgomery Worthington Smythe"))
    create(:event, group: owner.group, creator: owner, address: create(:address, name: "The Extraordinarily Long Named Community Hall Of Greater Springfield"))
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit new_group_event_path(owner.group)

    expect(page).to have_text "Maximilian Bartholomew Featherstonehaugh Montgomery Worthington Smythe"
    expect(horizontal_overflow).to eq 0
  end

  it "keeps the edit screen inside a phone's width with a long one-word manager, member and place name" do
    owner = create(:member, :active, :owner)
    long = create(:member, :active, group: owner.group, user: create(:user, first_name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious", last_name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious"))
    event = create(:event, group: owner.group, creator: owner, manager: long, address: create(:address, name: "SimpsoncalifragilisticexpialaciousannoyedgruntciousSimpsoncalifragilisticexpialaciousannoyedgruntcious"))
    create(:registration, event:, member: long, answer: :unanswered)
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit edit_group_event_path(owner.group, event)
    find("summary", text: "Who’s on the list").click

    expect(gap_to_row_end("#event_list li:first-child label.btn", "#event_list .collapse-content")).to be >= 0
    expect(horizontal_overflow).to eq 0
  end

  it "keeps the edit screen inside a phone's width with a long multi-word manager, member and place name" do
    owner = create(:member, :active, :owner)
    long = create(:member, :active, group: owner.group, user: create(:user, first_name: "Maximilian Bartholomew Featherstonehaugh", last_name: "Montgomery Worthington Smythe"))
    event = create(:event, group: owner.group, creator: owner, manager: long, address: create(:address, name: "The Extraordinarily Long Named Community Hall Of Greater Springfield"))
    create(:registration, event:, member: long, answer: :unanswered)
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit edit_group_event_path(owner.group, event)
    find("summary", text: "Who’s on the list").click

    expect(gap_to_row_end("#event_list li:first-child label.btn", "#event_list .collapse-content")).to be >= 0
    expect(horizontal_overflow).to eq 0
  end

  it "keeps the duplicate screen inside a phone's width with a long one-word event, manager and place name" do
    owner = create(:member, :active, :owner)
    long = create(:member, :active, group: owner.group, user: create(:user, first_name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious", last_name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious"))
    event = create(:event, group: owner.group, creator: owner, manager: long, name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious", address: create(:address, name: "SimpsoncalifragilisticexpialaciousannoyedgruntciousSimpsoncalifragilisticexpialaciousannoyedgruntcious"))
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit duplicate_group_event_path(owner.group, event)

    expect(page).to have_text "Simpsoncalifragilisticexpialaciousannoyedgruntcious Simpsoncalifragilisticexpialaciousannoyedgruntcious"
    expect(horizontal_overflow).to eq 0
  end

  it "keeps the duplicate screen inside a phone's width with a long multi-word event, manager and place name" do
    owner = create(:member, :active, :owner)
    long = create(:member, :active, group: owner.group, user: create(:user, first_name: "Maximilian Bartholomew Featherstonehaugh", last_name: "Montgomery Worthington Smythe"))
    event = create(:event, group: owner.group, creator: owner, manager: long, name: "The Extraordinarily Long Named Spring Concert Of The Riverside Community Choir", address: create(:address, name: "The Extraordinarily Long Named Community Hall Of Greater Springfield"))
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit duplicate_group_event_path(owner.group, event)

    expect(page).to have_text "Maximilian Bartholomew Featherstonehaugh Montgomery Worthington Smythe"
    expect(horizontal_overflow).to eq 0
  end

  # "Delete event | Cancel | Save changes" fits a 508px row, which a 540px window leaves, though Edit profile's wider row does not: the edit screen's row shares one line by its own width. Three equal shares of 508px less two 8px gaps.
  it "shares one line equally between the edit screen's three buttons where they fit" do
    actor = create(:member, :active, :events_administrator)
    event = create(:event, :from_the_future, group: actor.group)
    sign_in_as actor.user
    resize_to [ 540, 900 ]

    visit edit_group_event_path(event.group, event)

    expect(page).to have_button "Delete event"
    expect(form_actions_layout).to eq({ "buttons" => [ [ "Delete event", 164 ], [ "Cancel", 164 ], [ "Save changes", 164 ] ], "lines" => 1 })
  end

  # "Cancel | Create copy" fits the 288px row a 320px phone leaves, narrower than the new event screen's row needs. Half of it each, less the 8px gap.
  it "shares one line equally between the duplicate screen's two buttons on a 320px phone" do
    actor = create(:member, :active, :events_administrator)
    event = create(:event, :from_the_future, group: actor.group)
    sign_in_as actor.user
    resize_to [ 320, 700 ]

    visit duplicate_group_event_path(event.group, event)

    expect(page).to have_button "Create copy"
    expect(form_actions_layout).to eq({ "buttons" => [ [ "Cancel", 140 ], [ "Create copy", 140 ] ], "lines" => 1 })
  end

  it "paints the duplicate screen's note, with no accessibility violations" do
    actor = create(:member, :active, :events_administrator)
    event = create(:event, group: actor.group)
    sign_in_as actor.user

    visit duplicate_group_event_path(event.group, event)

    expect(page).to paint "[role=status].alert"
    expect(page).to be_accessible
  end

  # The name is hidden on every segment but the picked one, so which word shows is a fact about
  # the rendered page, and the saved status is what makes it a fact about the form.
  it "names the status segment the reader picks, and saves it" do
    actor = create(:member, :active, :events_administrator)
    event = create(:event, group: actor.group, status: :unconfirmed)
    sign_in_as actor.user

    visit edit_group_event_path(event.group, event)
    find(".join label.btn:has(input[value='confirmed'])").click

    expect(page).to have_css ".join label.btn span", text: "Confirmed", visible: :visible
    expect(page).to have_no_css ".join label.btn span", text: "Unconfirmed", visible: :visible
    click_button "Save changes"

    expect(page).to have_current_path group_event_path(event.group, event)
    expect(event.reload.status).to eq "confirmed"
  end

  # WHY: GHI-676 AC3. The save redirects to the event as a new history entry, so the list the event was opened from has to travel through the edit form to come back.
  it "returns the event's chevron to the list it was opened from after an edit is saved" do
    actor = create(:member, :active, :events_administrator)
    create_list(:event, 10, group: actor.group, creator: actor, starts_at: Time.utc(2030, 1, 1, 18), ends_at: Time.utc(2030, 1, 1, 19))
    create(:event, group: actor.group, creator: actor, name: "Concert", starts_at: Time.utc(2030, 1, 2, 18), ends_at: Time.utc(2030, 1, 2, 19))
    sign_in_as actor.user
    resize_to ViewportHelper::MOBILE

    visit group_events_path(actor.group, category: [ "other" ])
    load_more
    left = open_from_the_list "Concert", list: group_events_path(actor.group)
    rename_the_open_event_and_go_back

    expect(page).to have_current_path(left, url: true).and have_css("body[data-scroll-drift='0']")
  end

  # WHY: GHI-676 AC3. A row's pencil opens the edit form, not the event, so the list is handed to the event's own path for the save to land on.
  it "returns the event's chevron to the list after an edit opened from its row is saved" do
    actor = create(:member, :active, :events_administrator)
    create(:event, group: actor.group, creator: actor, name: "Concert", starts_at: Time.utc(2030, 1, 2, 18), ends_at: Time.utc(2030, 1, 2, 19))
    sign_in_as actor.user

    visit group_events_path(actor.group, category: [ "other" ])
    settled.click_link "Edit Concert"
    rename_the_edited_event_and_go_back

    expect(page).to have_current_path group_events_path(actor.group, category: [ "other" ])
  end

  # That one choice replaces the other is what only a browser's radio group does. The duplicate screen, because filling the list is a new event's choice and the copy arrives with its dates already filled.
  it "takes one way of filling the list" do
    actor = create(:member, :active, :events_administrator)
    event = create(:event, group: actor.group)
    sign_in_as actor.user

    visit duplicate_group_event_path(event.group, event)
    choose "Reserve a spot for every active member"
    choose "Request response from all active members"

    expect(page).to have_unchecked_field "Reserve a spot for every active member"
  end

  # WHY: GHI-613 AC3. Who is put on the list and asked is `spec/requests/events_spec.rb`'s; that the sheet's confirm lands the save with the request picked is what a browser adds.
  it "creates the copy with the request picked once the request's sheet is confirmed" do
    actor = create(:member, :active, :events_administrator)
    event = create(:event, group: actor.group)
    sign_in_as actor.user

    visit duplicate_group_event_path(event.group, event)
    choose "Request response from all active members"
    open_sheet { click_button "Create copy" }
    within("dialog[open]") { click_button "Create and send 2 requests" }

    expect(page).to have_text "Event was successfully created."
    expect(Registration.where(event: actor.group.events.where.not(id: event.id)).pluck(:answer_requested_at)).to match [ be_present, be_present ]
  end

  # WHY: GHI-613 AC3.
  it "creates the event from the new event screen once the request's sheet is confirmed" do
    actor = create(:member, :active, :events_administrator)
    sign_in_as actor.user

    visit new_group_event_path(actor.group)
    fill_in "event_name", with: "Rehearsal"
    fill_in "event_starts_at", with: Time.zone.local(2027, 1, 14, 19)
    fill_in "event_ends_at", with: Time.zone.local(2027, 1, 14, 21)
    choose "Request response from all active members"
    open_sheet { click_button "Create event" }
    within("dialog[open]") { click_button "Create and send 1 request" }

    expect(page).to have_text "Event was successfully created."
  end

  # WHY: GHI-647 AC2. What the sheet carries is `spec/requests/events_spec.rb`'s; which sentence and label show as the switch moves is what a browser adds.
  it "says nobody gets an email and offers Create and request without email once the switch is off" do
    open_request_sheet_on_a_new_event

    within("dialog[open]") { uncheck "Ask them by email" }

    within("dialog[open]") do
      expect(page).to have_text("Nobody gets an email.").and have_no_text("Creating the event emails every active member")
      expect(page).to have_css ".modal-action .btn-primary", exact_text: "Create and request without email"
    end
  end

  # WHY: GHI-647 AC2.
  it "says creating the event emails every active member and offers Create and send 1 request once the switch is back on" do
    open_request_sheet_on_a_new_event

    within("dialog[open]") do
      uncheck "Ask them by email"
      check "Ask them by email"

      expect(page).to have_text("Creating the event emails every active member, asking for their response.").and have_no_text("Nobody gets an email.")
      expect(page).to have_css ".modal-action .btn-primary", exact_text: "Create and send 1 request"
    end
  end

  # WHY: GHI-647 AC3 and AC4. Who is asked and that nobody is emailed is `spec/requests/events_spec.rb`'s; that the switch off in a browser posts the save without email and lands on the alert is what a browser adds.
  it "creates the event without email from the sheet and lands on the To do alert" do
    open_request_sheet_on_a_new_event

    create_without_email

    expect(page).to have_css "#to_do", text: "1 response requested. Nobody was emailed, so share the To do link instead."
    expect(page).to have_button "Copy the To do link"
  end

  # WHY: GHI-647 AC5. The copy opens the same form, so its sheet's switch posts the copy without email too.
  it "creates the copy without email from the sheet and lands on the To do alert" do
    open_request_sheet_on_a_copy(named: "Rehearsal")

    create_without_email

    expect(page).to have_css "#to_do", text: "2 responses requested. Nobody was emailed, so share the To do link instead."
    expect(page).to have_button "Copy the To do link"
  end

  # WHY: GHI-613 AC1. What the sheet says is `spec/requests/events_spec.rb`'s; that the press opens it rather than saving is what a browser adds.
  it "opens the request's confirm sheet from Create event and saves nothing" do
    actor = create(:member, :active, :events_administrator)
    sign_in_as actor.user
    visit new_group_event_path(actor.group)
    choose "Request response from all active members"
    record_turbo_submissions

    open_sheet { click_button "Create event" }

    expect(page).to have_css "dialog[open]", text: "Ask 1 member for a response?"
    expect(page.evaluate_script("window.submitted")).to eq []
    expect(page).to be_accessible
  end

  # WHY: GHI-613 AC1.
  it "opens the request's confirm sheet from Create copy and saves nothing" do
    actor = create(:member, :active, :events_administrator)
    event = create(:event, group: actor.group)
    sign_in_as actor.user
    visit duplicate_group_event_path(event.group, event)
    choose "Request response from all active members"
    record_turbo_submissions

    open_sheet { click_button "Create copy" }

    expect(page).to have_css "dialog[open]", text: "Ask 2 members for a response?"
    expect(page.evaluate_script("window.submitted")).to eq []
    expect(page).to be_accessible
  end

  # WHY: GHI-613 AC4.
  it "closes the request's confirm sheet on Close, leaving the form as it was filled" do
    event = open_request_sheet_on_a_copy(named: "Rehearsal")
    record_turbo_submissions

    within("dialog[open]") { click_button "Close" }

    expect(page).to have_no_css "dialog[open]"
    expect(page.evaluate_script("window.submitted")).to eq []
    expect([ find_field("event_name").value, find_field("Request response from all active members").checked? ]).to eq [ "Rehearsal", true ]
    expect(Event.where.not(id: event.id)).to be_empty
  end

  # WHY: GHI-613 AC4.
  it "closes the request's confirm sheet on Escape, leaving the form as it was filled" do
    event = open_request_sheet_on_a_copy(named: "Rehearsal")
    record_turbo_submissions

    find("dialog[open]").send_keys(:escape)

    expect(page).to have_no_css "dialog[open]"
    expect(page.evaluate_script("window.submitted")).to eq []
    expect([ find_field("event_name").value, find_field("Request response from all active members").checked? ]).to eq [ "Rehearsal", true ]
    expect(Event.where.not(id: event.id)).to be_empty
  end

  # WHY: GHI-613 AC4. A viewport corner through Ferrum's mouse, for the reasons `spec/system/confirm_sheet_spec.rb` gives on its own backdrop example.
  it "closes the request's confirm sheet on the backdrop, leaving the form as it was filled" do
    event = open_request_sheet_on_a_copy(named: "Rehearsal")
    record_turbo_submissions

    page.driver.browser.mouse.click(x: 4, y: 4)

    expect(page).to have_no_css "dialog[open]"
    expect(page.evaluate_script("window.submitted")).to eq []
    expect([ find_field("event_name").value, find_field("Request response from all active members").checked? ]).to eq [ "Rehearsal", true ]
    expect(Event.where.not(id: event.id)).to be_empty
  end

  # WHY: GHI-613 AC5.
  it "creates the copy at once when Not now is the pick" do
    actor = create(:member, :active, :events_administrator)
    event = create(:event, group: actor.group)
    sign_in_as actor.user

    visit duplicate_group_event_path(event.group, event)
    choose "Not now"
    click_button "Create copy"

    expect(page).to have_text "Event was successfully created."
  end

  # WHY: GHI-613 AC5. The sheet reads the pick at the press, so a request taken back opens nothing.
  it "creates the copy at once when the request is picked and then taken back" do
    actor = create(:member, :active, :events_administrator)
    event = create(:event, group: actor.group)
    sign_in_as actor.user

    visit duplicate_group_event_path(event.group, event)
    choose "Request response from all active members"
    choose "Not now"
    click_button "Create copy"

    expect(page).to have_text "Event was successfully created."
  end

  # WHY: a screen reader hears Create promise a dialog only while the press will open one.
  it "announces the request's sheet on Create copy only while the request is picked" do
    actor = create(:member, :active, :events_administrator)
    event = create(:event, group: actor.group)
    sign_in_as actor.user

    visit duplicate_group_event_path(event.group, event)
    expect(page).to have_checked_field "Reserve a spot for every active member"
    reserving = find_button("Create copy").then { [ it["aria-haspopup"], it["aria-controls"] ] }
    choose "Request response from all active members"
    requesting = find_button("Create copy").then { [ it["aria-haspopup"], it["aria-controls"] ] }
    choose "Not now"

    expect([ reserving, requesting, find_button("Create copy").then { [ it["aria-haspopup"], it["aria-controls"] ] } ]).to eq [ [ nil, nil ], [ "dialog", "request_all_event" ], [ nil, nil ] ]
  end

  # WHY: the sheet confirms the emails and replaces no validation, so a refused save draws the errors with the sheet closed (#613 N3).
  it "draws a refused save's errors with the request's sheet closed" do
    actor = create(:member, :active, :events_administrator)
    event = create(:event, group: actor.group)
    sign_in_as actor.user

    visit duplicate_group_event_path(event.group, event)
    fill_in "event_name", with: ""
    choose "Request response from all active members"
    open_sheet { click_button "Create copy" }
    within("dialog[open]") { click_button "Create and send 2 requests" }

    expect(page).to have_css "#event_name_error"
    expect(page).to have_no_css "dialog[open]"
  end

  # WHY: the only place the label a reader picks meets the status it writes, since the request specs post the value themselves.
  it "reserves a place when Reserve is the pick" do
    actor = create(:member, :active, :events_administrator)
    event = create(:event, group: actor.group)
    sign_in_as actor.user

    visit duplicate_group_event_path(event.group, event)
    choose "Not now"
    choose "Reserve a spot for every active member"
    click_button "Create copy"

    expect(page).to have_text "Event was successfully created."
    expect(Registration.where(event: actor.group.events.where.not(id: event.id)).pluck(:answer, :answer_requested_at).uniq).to eq [ [ "unanswered", nil ] ]
  end

  # Who lands on the list is `spec/requests/events_spec.rb`'s. That a press marks a row without saving and a second press unmarks it is what only a browser does.
  it "marks a member taken off without saving, and unmarks them on a second press" do
    actor = create(:member, :active, :events_administrator)
    event, leaving, = event_to_edit_the_list_of(actor)
    sign_in_as actor.user

    visit_list_of event
    press "Remove", leaving

    expect(page).to have_checked_field "Remove #{leaving.full_name}", visible: :all
    expect(event.registrations.pluck(:member_id)).to eq [ leaving.id ]
    press "Remove", leaving
    expect(page).to have_unchecked_field "Remove #{leaving.full_name}", visible: :all
  end

  it "strikes through a name marked to leave and underlines one marked to arrive" do
    actor = create(:member, :active, :events_administrator)
    event, leaving, arriving = event_to_edit_the_list_of(actor)
    sign_in_as actor.user

    visit_list_of event
    press "Remove", leaving
    press "Add", arriving

    expect([ leaving, arriving ].map { |member| name_decoration(member) }).to eq %w[ line-through underline ]
  end

  # WHY: a literal name, because the example finds the name by it, and a long Faker draw, or one carrying an apostrophe, decided whether it was found.
  it "sets a status badge 8px from the name" do
    actor = create(:member, :active, :events_administrator)
    create(:member, :paused, group: actor.group, user: create(:user, first_name: "Ben", last_name: "Cole"))
    event = create(:event, group: actor.group)
    sign_in_as actor.user

    visit_list_of event

    name = find("#event_list span", exact_text: "Ben Cole")
    expect(measure("arguments[0].nextElementSibling.getBoundingClientRect().left - arguments[0].getBoundingClientRect().right", name)).to eq 8
  end

  it "saves what is marked with the event" do
    actor = create(:member, :active, :events_administrator)
    event, leaving, arriving = event_to_edit_the_list_of(actor)
    sign_in_as actor.user

    visit_list_of event
    press "Remove", leaving
    press "Add", arriving
    click_button "Save changes"

    expect(page).to have_text "Event was successfully updated."
    expect(event.registrations.pluck(:member_id)).to eq [ arriving.id ]
  end

  # WHY: GHI-558 AC1. A toggle has a base-200 face of its own, which the tint is laid over, where daisyUI alone darkens it differently for hover and press.
  it "tints a list's + alike when pointed at and when pressed" do
    actor = create(:member, :active, :events_administrator)
    event, _, arriving = event_to_edit_the_list_of(actor)
    use_a_mouse
    sign_in_as actor.user
    prefer_colour_scheme :light

    visit_list_of event
    resting, hovered, pressed = faces_at_rest_pointed_at_and_pressed("label:has(input[aria-label='Add #{arriving.full_name}'])")

    expect(pressed).to eq hovered
    expect(pressed).not_to eq resting
    let_go_elsewhere
  end

  it "paints a pressed + and a pressed trash, with no accessibility violations, in light" do
    actor = create(:member, :active, :events_administrator)
    event, leaving, arriving = event_to_edit_the_list_of(actor)
    sign_in_as actor.user
    prefer_colour_scheme :light

    visit_list_of event
    press "Remove", leaving
    press "Add", arriving

    expect(page).to paint "label.btn:has(input[name='removing_ids[]']:checked)"
    expect(page).to paint "label.btn:has(input[name='adding_ids[]']:checked)"
    expect(page).to be_accessible
  end

  it "paints a pressed + and a pressed trash, with no accessibility violations, in dark" do
    actor = create(:member, :active, :events_administrator)
    event, leaving, arriving = event_to_edit_the_list_of(actor)
    sign_in_as actor.user
    prefer_colour_scheme :dark

    visit_list_of event
    press "Remove", leaving
    press "Add", arriving

    expect(page).to paint "label.btn:has(input[name='removing_ids[]']:checked)"
    expect(page).to paint "label.btn:has(input[name='adding_ids[]']:checked)"
    expect(page).to be_accessible
  end

  # WHY: axe does not measure a boundary, and an unpicked radio is nothing but its outline.
  it "draws an unpicked radio's outline at 3:1 in light" do
    event = event_at_a_saved_address
    sign_in_as event.creator.user
    prefer_colour_scheme :light

    visit edit_group_event_path(event.group, event)

    expect(border_contrast("input.radio:not(:checked)")).to be >= ContrastHelper::WCAG_NON_TEXT
  end

  it "draws an unpicked radio's outline at 3:1 in dark" do
    event = event_at_a_saved_address
    sign_in_as event.creator.user
    prefer_colour_scheme :dark

    visit edit_group_event_path(event.group, event)

    expect(border_contrast("input.radio:not(:checked)")).to be >= ContrastHelper::WCAG_NON_TEXT
  end

  # WHY: the outline rule draws a line only for what is not picked, and daisyUI's full ink is what ties a picked radio's ring to its dot.
  it "leaves a picked radio's outline in full ink" do
    event = event_at_a_saved_address
    sign_in_as event.creator.user
    prefer_colour_scheme :light

    visit edit_group_event_path(event.group, event)

    expect(border_contrast("input.radio:checked")).to eq text_contrast("input.radio:checked")
  end

  # WHY: `.radio:focus-visible` and an outline rule written as `.radio:not(:checked)` tie on specificity, so the later one would take the focus border away. Nothing is picked on a new event and the new-address fields are hidden, so Shift+Tab from the description lands on the last Where row. Ferrum's keyboard rather than `send_keys`, which clicks its element first and would pick the radio. The style matcher retries, which waits out daisyUI's border transition.
  it "keeps a focused unpicked radio's border in primary" do
    event = event_at_a_saved_address
    sign_in_as event.creator.user
    prefer_colour_scheme :light

    visit new_group_event_path(event.group)
    find_by_id("event_description").click
    page.driver.browser.keyboard.type([ :shift, :tab ])

    expect(page).to have_css "input.radio:focus-visible:not(:checked)", style: { "border-top-width" => "2px", "border-top-color" => "rgb(140, 73, 26)" }
  end

  it "unfolds the new-address fields when New address is picked, and saves with them" do
    actor = create(:member, :active, :events_administrator)
    event = create(:event, group: actor.group)
    sign_in_as actor.user

    visit edit_group_event_path(event.group, event)
    expect(page).to have_field "event_address_attributes_name", visible: :hidden
    choose "New address…"
    fill_in "event_address_attributes_name", with: "Village Hall"
    click_button "Save changes"

    expect(page).to have_current_path group_event_path(event.group, event)
  end

  it "shows the typed new address again when the save is refused" do
    actor = create(:member, :active, :events_administrator)
    event = create(:event, group: actor.group)
    sign_in_as actor.user

    visit edit_group_event_path(event.group, event)
    fill_in "event_name", with: ""
    choose "New address…"
    fill_in "event_address_attributes_name", with: "Village Hall"
    click_button "Save changes"

    expect(page).to have_css "#event_name_error"
    expect(page).to have_field "event_address_attributes_name", with: "Village Hall"
  end

  # WHY: the pencil is taller than the row's text, so without care picking a place would push every row below it down.
  it "moves the pencil to the place being picked without moving the rows" do
    actor = create(:member, :active, :events_administrator)
    event = create(:event, group: actor.group, address: create(:address, name: "Studio A"))
    other = create(:event, group: actor.group, address: create(:address, name: "Studio B"))
    sign_in_as actor.user
    tops = "[...document.querySelectorAll('input[name=\"event[address_id]\"]')].map(radio => Math.round(radio.getBoundingClientRect().top))"

    visit edit_group_event_path(event.group, event)
    before = measure(tops)
    choose "Studio B"

    expect(page.all("a[aria-label='Edit place']").map { it["href"] }).to contain_exactly(end_with(edit_address_path(other.address)))
    expect(measure(tops)).to eq before
  end

  it "opens the picked address's own form from its pencil" do
    actor = create(:member, :active, :events_administrator)
    venue = create(:address, name: "Studio B")
    event = create(:event, group: actor.group, address: venue)
    sign_in_as actor.user

    visit edit_group_event_path(event.group, event)
    correction = window_opened_by { click_link "Edit place" }

    within_window(correction) { expect(page).to have_current_path edit_address_path(venue) }
  end

  it "returns to the events list when the new event screen is cancelled" do
    actor = create(:member, :active, :events_administrator)
    sign_in_as actor.user

    visit new_group_event_path(actor.group)
    click_link "Cancel"

    expect(page).to have_current_path group_events_path(actor.group)
  end

  it "returns to the event when the edit screen is cancelled" do
    actor = create(:member, :active, :events_administrator)
    event = create(:event, group: actor.group)
    sign_in_as actor.user

    visit edit_group_event_path(event.group, event)
    click_link "Cancel"

    expect(page).to have_current_path group_event_path(event.group, event)
  end

  it "lands on the events list once Delete is confirmed" do
    actor = create(:member, :active, :events_administrator)
    event = create(:event, group: actor.group)
    sign_in_as actor.user

    visit edit_group_event_path(event.group, event)
    open_sheet { find("button[form='#{dom_id(event, :confirm_delete)}_form']").click }
    within("dialog[open]") { click_button "Delete event" }

    expect(page).to have_current_path group_events_path(event.group)
    expect(Event.exists?(event.id)).to be false
  end

  private
    # WHY: the list's URL takes the cursor once the next rows have landed, so the URL left behind is read only after it does.
    def load_more
      settled.click_link "Load more"
      expect(page).to have_current_path(/after=/)
    end

    def rename_the_open_event_and_go_back
      settled.click_link "Edit"
      rename_the_edited_event_and_go_back
    end

    def rename_the_edited_event_and_go_back
      settled.fill_in "event_name", with: "Renamed"
      settled.click_button "Save changes"
      # WHY: the edit form's chevron is a "Back" too, so the event's own title is waited for before its chevron is pressed.
      find "h1", exact_text: "Event"
      settled.click_link "Back"
    end

    # WHY: the submission is recorded where Turbo starts it, so a submit the sheet stopped never appears, and reading the database instead would race a request still in flight.
    def record_turbo_submissions
      page.execute_script <<~JAVASCRIPT
        window.submitted = []
        document.addEventListener("turbo:submit-start", event => window.submitted.push(event.target.action))
      JAVASCRIPT
    end

    # WHY: the label is checked before the press, because the button's text holds both labels and would match with the switch still on. As `spec/system/event_detail_spec.rb`'s `request_without_email` does for the roster.
    def create_without_email
      within("dialog[open]") do
        uncheck "Ask them by email"
        expect(page).to have_css ".modal-action .btn-primary", exact_text: "Create and request without email"
        click_button "Create and request without email"
      end
    end

    def open_request_sheet_on_a_new_event
      actor = create(:member, :active, :events_administrator)
      sign_in_as actor.user
      visit new_group_event_path(actor.group)
      fill_in "event_name", with: "Rehearsal"
      fill_in "event_starts_at", with: Time.zone.local(2027, 1, 14, 19)
      fill_in "event_ends_at", with: Time.zone.local(2027, 1, 14, 21)
      choose "Request response from all active members"
      open_sheet { click_button "Create event" }
    end

    # The copy screen with `named` typed as its name, the request picked and its sheet open.
    def open_request_sheet_on_a_copy(named:)
      actor = create(:member, :active, :events_administrator)
      event = create(:event, group: actor.group)
      sign_in_as actor.user
      visit duplicate_group_event_path(event.group, event)
      fill_in "event_name", with: named
      choose "Request response from all active members"
      open_sheet { click_button "Create copy" }
      event
    end

    # An event with one member on its list and one active member off it, in the actor's group.
    # WHY: literal names, because `press` quotes each one in a CSS selector and a Faker name carrying an apostrophe would end the string early.
    def event_to_edit_the_list_of(actor)
      event = create(:event, group: actor.group)
      leaving = create(:registration, event:, member: create(:member, :active, group: event.group, user: create(:user, :with_full_profile, first_name: "Ben", last_name: "Cole"))).member
      arriving = create(:member, :active, group: event.group, user: create(:user, :with_full_profile, first_name: "Carla", last_name: "Duke"))
      [ event, leaving, arriving ]
    end

    # The list's buttons are labels around a visually hidden checkbox, which carries the name.
    def visit_list_of(event)
      visit edit_group_event_path(event.group, event)
      find("summary", text: "Who’s on the list").click
    end

    def press(verb, member)
      find("label:has(input[aria-label='#{verb} #{member.full_name}'])").click
    end

    def name_decoration(member)
      evaluate_script("getComputedStyle(arguments[0]).textDecorationLine", find("#event_list span", exact_text: member.full_name))
    end

    def event_at_a_saved_address
      actor = create(:member, :active, :events_administrator)

      create(:event, group: actor.group, creator: actor, address: create(:address, name: "Studio B"))
    end
end
