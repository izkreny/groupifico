require "rails_helper"

# Only what a browser adds. Which controls a given reader is offered, which rows the roster lists
# and in what order are `spec/requests/events_spec.rb`'s assertions, and per the duplication rule in
# `.agents/testing.md` none of them comes back here.
#
# What no request spec can reach: that the disclosure actually folds the roster away and unfolds it
# when the counts are pressed, that the card and a row's lit pill paint against the surface behind
# them in both themes, that a requested row's paper plane is tinted where the row of a member never asked has a plain one,
# that an owner's row of controls fits a phone, and where the roster's pill, its paper plane, Request
# response for every reserved spot and the pencil land.
#
# Neither paper plane nor Request response for every reserved spot takes a `paint` assertion, and both were measured rather
# than assumed: the planes are ghost buttons, and Request response for every reserved spot is an
# outlined `btn` with no face of its own, so each scores exactly 1. A
# face-less control is seen by its glyph, its label and its outline, so that is what they assert instead: the
# planes against the 3:1 WCAG requires of an icon, Request response for every reserved spot's label against the 4.5:1 it requires of text and its outline against the 3:1 a control's boundary needs.
# A soft primary face on the requested plane scored 1.01 in organic, which is a tint nobody can see, so
# the tint is the glyph's colour and is compared directly.
#
# `.card` rather than `.card.bg-base-200`, so the assertion reads the rendered colour rather than
# the class that requests it, as `spec/system/events_list_spec.rb` explains.
RSpec.describe "The event detail", type: :system do
  it "paints the card and tints the requested row's paper plane, in light" do
    owner, event, = rostered_event
    sign_in_as owner.user
    prefer_colour_scheme :light

    visit group_event_path(event.group, event)
    open_roster

    expect(rendered_colour_scheme).to eq "light"
    expect(page).to paint ".card"
    expect(colour_of("Response requested from Carla Duke")).not_to eq colour_of("Request a response from Ben Cole")
  end

  it "shows the planes and Request response for every reserved spot by their glyphs and label in light" do
    owner, event, = rostered_event
    sign_in_as owner.user
    prefer_colour_scheme :light

    visit group_event_path(event.group, event)
    open_roster

    expect(rendered_colour_scheme).to eq "light"
    expect(text_contrast("[aria-label='Response requested from Carla Duke']")).to be >= ContrastHelper::WCAG_NON_TEXT
    expect(text_contrast("[aria-label^='Request a response from Ben Cole']")).to be >= ContrastHelper::WCAG_NON_TEXT
    expect(text_contrast(request_every_reserved_spot(event))).to be >= ContrastHelper::WCAG_AA
  end

  it "shows the same three in dark" do
    owner, event, = rostered_event
    sign_in_as owner.user
    prefer_colour_scheme :dark

    visit group_event_path(event.group, event)
    open_roster

    expect(rendered_colour_scheme).to eq "dark"
    expect(text_contrast("[aria-label='Response requested from Carla Duke']")).to be >= ContrastHelper::WCAG_NON_TEXT
    expect(text_contrast("[aria-label^='Request a response from Ben Cole']")).to be >= ContrastHelper::WCAG_NON_TEXT
    expect(text_contrast(request_every_reserved_spot(event))).to be >= ContrastHelper::WCAG_AA
  end

  it "paints the card and tints the same plane in dark" do
    owner, event, = rostered_event
    sign_in_as owner.user
    prefer_colour_scheme :dark

    visit group_event_path(event.group, event)
    open_roster

    expect(rendered_colour_scheme).to eq "dark"
    expect(page).to paint ".card"
    expect(colour_of("Response requested from Carla Duke")).not_to eq colour_of("Request a response from Ben Cole")
  end

  # WHY: the glyph rather than the pill, so the surface measured against is the pill's own face.
  it "shows a row's lit pill by its glyph in light" do
    owner, event, = rostered_event
    sign_in_as owner.user
    prefer_colour_scheme :light

    visit group_event_path(event.group, event)
    open_roster

    expect(rendered_colour_scheme).to eq "light"
    expect(text_contrast("##{roster_row(owner)} .btn[aria-current='true'] svg")).to be >= ContrastHelper::WCAG_NON_TEXT
  end

  # 320px is narrower than any phone the app is laid out for, so the question and its buttons cannot share a line there.
  it "puts the answer buttons 16px beside the question on a wide screen, and 8px below it when they do not fit" do
    owner, event, = rostered_event
    sign_in_as owner.user
    offset = "(([ words, yes ]) => [ Math.round(yes.top - words.top), Math.round(yes.top - words.bottom), Math.round(yes.left - words.right) ])([ document.evaluate(\"//p[normalize-space()='Are you coming?']\", document).iterateNext(), [ ...document.querySelectorAll('form.button_to button') ].find(button => button.textContent.trim() == 'Yes') ].map(element => element.getBoundingClientRect()))"

    resize_to [ 1280, 900 ]
    visit group_event_path(event.group, event)
    wide = measure(offset)
    resize_to [ 320, 800 ]

    expect([ wide.first.abs <= 8, wide.last, measure(offset)[1] ]).to eq [ true, 16, 8 ]
  end

  it "draws each labelled button's icon at 20px, 8px before its label" do
    owner, event, = rostered_event
    sign_in_as owner.user

    visit group_event_path(event.group, event)
    open_roster

    measures = [ "Yes", "Maybe", "No", "Request response for every reserved spot" ].map { |label| settled.find(".btn", exact_text: label).evaluate_script(<<~JS) }
      ((icon, label) => [ icon.width, Math.round(label.left - icon.right) ])(this.querySelector("svg").getBoundingClientRect(), (range => { range.selectNodeContents([ ...this.childNodes ].findLast(node => node.textContent.trim())); return range.getBoundingClientRect() })(document.createRange()))
    JS
    expect(measures).to all eq [ 20, 8 ]
  end

  # The chosen answer is solid in its status colour, so its icon takes the button's content colour; the others carry the status colour on the icon, where it has to clear 3:1 on the page.
  it "colours the icons of the answers not chosen, and reads them on the page" do
    owner, event, = rostered_event
    sign_in_as owner.user

    visit group_event_path(event.group, event)

    icons = %w[ Yes Maybe No ].to_h { |answer| [ answer, find("form.button_to button", exact_text: answer).evaluate_script("this.querySelector('svg').getAttribute('class')") ] }
    expect(icons.transform_values { it[/text-(success|warning|error)/] }).to eq "Yes" => nil, "Maybe" => "text-warning", "No" => "text-error"
    expect(%w[ Maybe No ].map { text_contrast("form.button_to button:not([aria-current]) svg.text-#{it == "Maybe" ? "warning" : "error"}") }).to all be >= ContrastHelper::WCAG_NON_TEXT
  end

  # The question reads as one line with its buttons, so it takes their weight while keeping its own size.
  it "sets the question in the answer buttons' weight" do
    owner, event, = rostered_event
    sign_in_as owner.user

    visit group_event_path(event.group, event)

    weights = [ find("p", exact_text: "Are you coming?"), find("form.button_to button", exact_text: "Yes") ].map { it.evaluate_script("getComputedStyle(this).fontWeight") }
    expect(weights.uniq).to eq [ "600" ]
  end

  # WHY: GHI-538 AC1. Which member is offered the buttons is `spec/requests/events_spec.rb`'s; that an unanswered member's press lands back on the event with Yes chosen is what a browser adds.
  it "takes an unanswered member's answer and lands back on the event" do
    owner, event, ben = rostered_event
    sign_in_as ben.user

    visit group_event_path(owner.group, event)
    click_button "Yes"

    expect(page).to have_css "form.button_to button[aria-current='true']", exact_text: "Yes"
    expect(page).to have_current_path group_event_path(owner.group, event)
    expect(event.registration_for(ben).reload).to be_yes
    expect(page).to be_accessible
  end

  # An answer re-sorts the roster, and the browser's scroll anchoring would follow the moved row; the view stays where it was when the button was pressed. Five yeses ahead of fifteen maybes, the answered one mid-screen, is the shape it was seen jumping on.
  it "keeps the view where it was when an answer re-sorts the roster" do
    owner, event, = rostered_event
    ("A".."T").each_with_index { |letter, i| create(:registration, event:, answer: i < 5 ? :yes : :maybe, member: create(:member, :active, group: owner.group, user: create(:user, :with_full_profile, first_name: "#{letter}lex", last_name: "#{letter}ox"))) }
    sign_in_as owner.user
    resize_to [ 1280, 700 ]

    visit group_event_path(event.group, event)
    open_roster(sorted_by: "Response")
    settled.execute_script("document.querySelector(`[aria-label='Yes for Mlex Mox']`).scrollIntoView({ block: 'center' }); document.addEventListener('turbo:submit-start', () => window.held = scrollY, { once: true })")
    click_button "Yes for Mlex Mox"

    expect(page).to have_css "button[aria-label='Yes for Mlex Mox'][aria-current='true']"
    expect(measure("[ window.held > 0, scrollY - window.held ]")).to eq [ true, 0 ]
  end

  # A morph keeps the page's own elements, so a property set on one survives it where a redraw would not; the fold is the reader's, opened by hand rather than by the URL.
  it "answers from the roster in place, the page morphed and the roster still open" do
    owner, event, ben = rostered_event
    sign_in_as owner.user

    visit group_event_path(event.group, event)
    open_roster
    page.execute_script("document.querySelector('main').marked = true")
    click_button "Yes for Ben Cole"

    expect(page).to have_css "button[aria-label='Yes for Ben Cole'][aria-current='true']"
    expect([ page.evaluate_script("document.querySelector('main').marked"), find("summary", text: "Who’s coming").evaluate_script("this.parentElement.open") ]).to eq [ true, true ]
    expect(ben.registrations.sole.reload).to be_yes
  end

  # 8px above and below a row's 32px buttons, in place of daisyUI's own cell padding, makes it 48px, and the table's own 1px divider 49.
  it "draws an owner's roster rows 49px tall, divider included" do
    owner, event, ben = rostered_event
    sign_in_as owner.user

    visit group_event_path(event.group, event)
    open_roster

    expect(settled.find_by_id(roster_row(ben)).evaluate_script("this.getBoundingClientRect().height")).to eq 49
  end

  # daisyUI fills a button carrying aria-current, so the lit pill would stand out by a fill its unlit neighbours lack.
  it "lights a row's pill by its colour alone, with no fill behind it" do
    owner, event, = rostered_event
    sign_in_as owner.user

    visit group_event_path(event.group, event)
    open_roster

    fills = find_by_id(roster_row(owner)).evaluate_script(<<~JS)
      [...this.querySelectorAll("button[aria-label*=' for ']")].map(pill => getComputedStyle(pill).backgroundColor)
    JS
    expect([ fills.size, fills.uniq ]).to eq [ 3, [ "rgba(0, 0, 0, 0)" ] ]
  end

  it "shows the same glyph in dark" do
    owner, event, = rostered_event
    sign_in_as owner.user
    prefer_colour_scheme :dark

    visit group_event_path(event.group, event)
    open_roster

    expect(rendered_colour_scheme).to eq "dark"
    expect(text_contrast("##{roster_row(owner)} .btn[aria-current='true'] svg")).to be >= ContrastHelper::WCAG_NON_TEXT
  end

  it "has no accessibility violations with an owner's roster open, in light" do
    owner, event, = rostered_event
    sign_in_as owner.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit group_event_path(event.group, event)
    open_roster

    expect(rendered_colour_scheme).to eq "light"
    expect(page).to be_accessible
  end

  it "has no accessibility violations with an owner's roster open, in dark" do
    owner, event, = rostered_event
    sign_in_as owner.user
    prefer_colour_scheme :dark
    resize_to ViewportHelper::MOBILE

    visit group_event_path(event.group, event)
    open_roster

    expect(rendered_colour_scheme).to eq "dark"
    expect(page).to be_accessible
  end

  # A plain member's rows are answer icons alone, so this is the variant where the icon is the whole of what a row says.
  it "paints a plain member's answer icons, with no accessibility violations" do
    owner, event, ben = rostered_event
    member = create(:member, :active, group: owner.group)
    create(:registration, event:, member:, answer: :maybe)
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_event_path(event.group, event)
    open_roster

    expect(text_contrast("##{roster_row(member)} span[title]")).to be >= ContrastHelper::WCAG_NON_TEXT
    expect(page).to be_accessible
  end

  # The `<details>` is the whole mechanism: the rows are in the markup either way, and only the
  # browser decides whether they show.
  it "keeps the roster folded until Who’s coming is pressed" do
    owner, event, ben = rostered_event
    sign_in_as owner.user

    visit group_event_path(event.group, event)
    expect(page).to have_css "summary", text: "Who’s coming"
    expect(page).to have_no_css "##{roster_row(ben)}", visible: :visible

    open_roster

    expect(page).to have_css "##{roster_row(ben)}", visible: :visible
  end

  # Three pills beside a name is the widest row the screen draws, and whether it
  # fits is geometry the markup cannot state. Measured at the row's last control rather than off the
  # document, because the collapse clips what overflows it: a row 600px wide was watched leaving the
  # page's scroll width untouched while its last control sat out of reach past the card's edge.
  it "fits an owner's widest row inside the card on a phone" do
    owner, event, ben = rostered_event
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit group_event_path(event.group, event)
    open_roster

    expect(gap_to_row_end("##{roster_row(ben)} [aria-label='No for Ben Cole']", ".card-body")).to be >= 0
  end

  # A member with no profile is drawn by their email, one word a table cell will not break by itself, so it would widen the list past the card. The row with the most controls is the one that would leave it.
  it "fits the list inside the card on a phone when a name is one long word" do
    owner, event, ben = rostered_event
    create(:registration, event:, answer: :yes, member: create(:member, :active, group: event.group, user: create(:user, email: "bartholomew.featherstonehaugh.maximilian@example.com")))
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit group_event_path(event.group, event)
    open_roster

    expect(gap_to_row_end("##{roster_row(ben)} [aria-label='No for Ben Cole']", ".card-body")).to be >= 0
  end

  # WHY: #368; the screen wraps a long event name and place name, and trims the manager's name, which links to their screen; Duplicate and Edit, the place and the credits stay inside it.
  it "wraps a long one-word event and place name and trims the manager's on a phone" do
    owner = create(:member, :active, :owner)
    manager = create(:member, :active, group: owner.group, user: create(:user, first_name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious", last_name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious"))
    event = create(:event, group: owner.group, creator: owner, manager:, name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious", address: create(:address, name: "SimpsoncalifragilisticexpialaciousannoyedgruntciousSimpsoncalifragilisticexpialaciousannoyedgruntcious", city: "Zagreb"))
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit group_event_path(event.group, event)

    expect(gap_to_row_end("main a[aria-label='Edit']", "##{ActionView::RecordIdentifier.dom_id(event)}")).to be >= 0
    expect(gap_to_row_end("##{ActionView::RecordIdentifier.dom_id(event)} a[target='_blank']", "##{ActionView::RecordIdentifier.dom_id(event)}")).to be >= 0
    expect(truncated?("##{ActionView::RecordIdentifier.dom_id(event)} a[href='#{group_member_path(owner.group, manager)}']")).to be true
    expect(horizontal_overflow).to eq 0
  end

  # WHY: GHI-522 AC6.
  it "wraps a long place name and draws it whole on a phone" do
    member = create(:member, :active)
    event = create(:event, group: member.group, creator: member, address: create(:address, name: "The Extraordinarily Long Named Community Hall Of Greater Springfield", city: "Zagreb"))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_event_path(event.group, event)

    name = "##{ActionView::RecordIdentifier.dom_id(event)} a[target='_blank'] span:first-child"
    expect(settled.find(name).evaluate_script("this.clientHeight / parseFloat(getComputedStyle(this).lineHeight)")).to eq 2
    expect(truncated?(name)).to be false
  end

  # WHY: GHI-522 AC5. A short name leaves room beside it, so only its own box puts the address under it.
  it "starts a place's short address on the line under its name" do
    member = create(:member, :active)
    event = create(:event, group: member.group, creator: member, address: create(:address, name: "Hall", street_name: "Obala", building_number: "14", city: "Zagreb"))
    sign_in_as member.user

    visit group_event_path(event.group, event)

    link = settled.find("##{ActionView::RecordIdentifier.dom_id(event)} a[target='_blank']")
    expect(link.text).to eq "Hall\nObala 14, Zagreb"
    expect(link.evaluate_script("this.lastElementChild.getBoundingClientRect().top - this.firstElementChild.getBoundingClientRect().bottom")).to eq 0
  end

  # WHY: #368, RF9; the credits' cap is a phone's, so a desktop line with room draws a name longer than it whole.
  it "draws a credited name whole on a desktop" do
    owner = create(:member, :active, :owner)
    manager = create(:member, :active, group: owner.group, user: create(:user, first_name: "Bartholomew", last_name: "Žagar"))
    event = create(:event, group: owner.group, creator: owner, manager:)
    sign_in_as owner.user
    resize_to ViewportHelper::DESKTOP

    visit group_event_path(event.group, event)

    expect(truncated?("##{ActionView::RecordIdentifier.dom_id(event)} a[href='#{group_member_path(owner.group, manager)}']")).to be false
  end

  # WHY: GHI-567 AC1, AC3; the suite's browser cannot hover, as a phone cannot, so the place's and the credited names' mark has to show at rest.
  it "underlines the place and both credited names where nothing hovers, in light, with no accessibility violations" do
    owner = create(:member, :active, :owner)
    manager = create(:member, :active, group: owner.group)
    event = create(:event, group: owner.group, creator: owner, manager:, address: create(:address, street_name: "Obala", building_number: "14", city: "Zagreb"))
    sign_in_as owner.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit group_event_path(event.group, event)

    expect(rendered_colour_scheme).to eq "light"
    expect(page.evaluate_script("[...document.querySelectorAll('##{ActionView::RecordIdentifier.dom_id(event)} a.link')].map((a) => getComputedStyle(a).textDecorationLine)")).to eq %w[ underline underline underline ]
    expect(page).to be_accessible
  end

  # WHY: GHI-567 AC1, AC3.
  it "underlines the place and both credited names where nothing hovers, in dark, with no accessibility violations" do
    owner = create(:member, :active, :owner)
    manager = create(:member, :active, group: owner.group)
    event = create(:event, group: owner.group, creator: owner, manager:, address: create(:address, street_name: "Obala", building_number: "14", city: "Zagreb"))
    sign_in_as owner.user
    prefer_colour_scheme :dark
    resize_to ViewportHelper::MOBILE

    visit group_event_path(event.group, event)

    expect(rendered_colour_scheme).to eq "dark"
    expect(page.evaluate_script("[...document.querySelectorAll('##{ActionView::RecordIdentifier.dom_id(event)} a.link')].map((a) => getComputedStyle(a).textDecorationLine)")).to eq %w[ underline underline underline ]
    expect(page).to be_accessible
  end

  it "wraps a long multi-word event and place name and keeps both credits on one line on a phone" do
    owner = create(:member, :active, :owner)
    manager = create(:member, :active, group: owner.group, user: create(:user, first_name: "Maximilian Bartholomew Featherstonehaugh", last_name: "Montgomery Worthington Smythe"))
    event = create(:event, group: owner.group, creator: owner, manager:, name: "The Extraordinarily Long Named Spring Concert Of The Riverside Community Choir", address: create(:address, name: "The Extraordinarily Long Named Community Hall Of Greater Springfield", city: "Zagreb"))
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit group_event_path(event.group, event)

    expect(gap_to_row_end("main a[aria-label='Edit']", "##{ActionView::RecordIdentifier.dom_id(event)}")).to be >= 0
    expect(gap_to_row_end("##{ActionView::RecordIdentifier.dom_id(event)} a[target='_blank']", "##{ActionView::RecordIdentifier.dom_id(event)}")).to be >= 0
    expect(measure("[...document.querySelectorAll('##{ActionView::RecordIdentifier.dom_id(event)} a[href*=\"/members/\"]')].map((a) => a.getBoundingClientRect().top)").uniq.size).to eq 1
    expect(horizontal_overflow).to eq 0
  end

  # WHY: #368; the roster's name cell wraps a long name, so the row's pills stay inside the card.
  # WHY: GHI-523 AC4 and AC7. The name links to the member's screen, which draws it whole, so a name with no space or hyphen breaks inside its cell and clamps at two lines.
  it "clamps a long one-word name at two lines and fits the list inside the card on a phone" do
    owner, event, long = long_named_roster(first_name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious", last_name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious")
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit group_event_path(event.group, event)
    open_roster

    expect(clamped_lines("##{roster_row(long)} td:first-child a")).to eq 2
    expect(gap_to_row_end("##{roster_row(long)} [aria-label^='No for']", ".card-body")).to be >= 0
    expect(horizontal_overflow).to eq 0
  end

  # WHY: GHI-523 AC4.
  it "clamps a long multi-word name at two lines and fits the list inside the card on a phone, with no accessibility violations" do
    owner, event, long = long_named_roster(first_name: "Maximilian Bartholomew Featherstonehaugh", last_name: "Montgomery Worthington Smythe")
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit group_event_path(event.group, event)
    open_roster

    expect(clamped_lines("##{roster_row(long)} td:first-child a")).to eq 2
    expect(gap_to_row_end("##{roster_row(long)} [aria-label^='No for']", ".card-body")).to be >= 0
    expect(horizontal_overflow).to eq 0
    expect(page).to be_accessible
  end

  # WHY: #368; the plane's dialog names the member in its heading, so it wraps a long name inside the box, read off the box's own scroll width because the dialog sits in the top layer, outside the document's.
  it "wraps a long one-word name in Send again's dialog on a phone" do
    owner = create(:member, :active, :owner)
    event = create(:event, group: owner.group, creator: owner, status: :confirmed, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
    long = create(:registration, event:, answer: :unanswered, answer_requested_at: 1.day.ago, member: create(:member, :active, group: owner.group, user: create(:user, first_name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious", last_name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious"))).member
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit group_event_path(event.group, event)
    open_roster
    open_sheet { click_button "Response requested from #{long.full_name}" }

    expect(page).to have_css "dialog[open] .modal-box", style: { opacity: "1" }
    expect(measure("(box => box.scrollWidth - box.clientWidth)(document.querySelector('dialog[open] .modal-box'))")).to eq 0
  end

  it "wraps a long multi-word name in Send again's dialog on a phone" do
    owner = create(:member, :active, :owner)
    event = create(:event, group: owner.group, creator: owner, status: :confirmed, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
    long = create(:registration, event:, answer: :unanswered, answer_requested_at: 1.day.ago, member: create(:member, :active, group: owner.group, user: create(:user, first_name: "Maximilian Bartholomew Featherstonehaugh", last_name: "Montgomery Worthington Smythe"))).member
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit group_event_path(event.group, event)
    open_roster
    open_sheet { click_button "Response requested from #{long.full_name}" }

    expect(page).to have_css "dialog[open] .modal-box", style: { opacity: "1" }
    expect(measure("(box => box.scrollWidth - box.clientWidth)(document.querySelector('dialog[open] .modal-box'))")).to eq 0
  end

  # WHY: #368; when the member stops being active between the page drawing and the press, Send again answers with an info flash that names them, so it wraps a long name and keeps Dismiss inside the alert.
  it "wraps a long one-word name in Send again's info on a phone" do
    owner = create(:member, :active, :owner)
    registration = create(:registration, answer: :unanswered, answer_requested_at: 1.day.ago, event: create(:event, group: owner.group, creator: owner, status: :confirmed, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours), member: create(:member, :active, group: owner.group, user: create(:user, first_name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious", last_name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious")))
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit group_event_path(owner.group, registration.event)
    registration.member.update!(status: :paused)
    send_again_to(registration.member)

    expect(page).to have_css "#info"
    expect(gap_to_row_end("#info [aria-label='Dismiss']", "#info")).to be >= 0
    expect(horizontal_overflow).to eq 0
  end

  it "wraps a long multi-word name in Send again's info on a phone" do
    owner = create(:member, :active, :owner)
    registration = create(:registration, answer: :unanswered, answer_requested_at: 1.day.ago, event: create(:event, group: owner.group, creator: owner, status: :confirmed, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours), member: create(:member, :active, group: owner.group, user: create(:user, first_name: "Maximilian Bartholomew Featherstonehaugh", last_name: "Montgomery Worthington Smythe")))
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit group_event_path(owner.group, registration.event)
    registration.member.update!(status: :paused)
    send_again_to(registration.member)

    expect(page).to have_css "#info"
    expect(gap_to_row_end("#info [aria-label='Dismiss']", "#info")).to be >= 0
    expect(horizontal_overflow).to eq 0
  end

  # WHY: #368; Send again's notice names the member, so it wraps a long name and keeps Dismiss inside the alert.
  it "wraps a long one-word name in Send again's notice on a phone" do
    owner = create(:member, :active, :owner)
    event = create(:event, group: owner.group, creator: owner, status: :confirmed, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
    long = create(:registration, event:, answer: :unanswered, answer_requested_at: 1.day.ago, member: create(:member, :active, group: owner.group, user: create(:user, first_name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious", last_name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious"))).member
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit group_event_path(event.group, event)
    send_again_to(long)

    expect(page).to have_css "#notice"
    expect(gap_to_row_end("#notice [aria-label='Dismiss']", "#notice")).to be >= 0
    expect(horizontal_overflow).to eq 0
  end

  it "wraps a long multi-word name in Send again's notice on a phone" do
    owner = create(:member, :active, :owner)
    event = create(:event, group: owner.group, creator: owner, status: :confirmed, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
    long = create(:registration, event:, answer: :unanswered, answer_requested_at: 1.day.ago, member: create(:member, :active, group: owner.group, user: create(:user, first_name: "Maximilian Bartholomew Featherstonehaugh", last_name: "Montgomery Worthington Smythe"))).member
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit group_event_path(event.group, event)
    send_again_to(long)

    expect(page).to have_css "#notice"
    expect(gap_to_row_end("#notice [aria-label='Dismiss']", "#notice")).to be >= 0
    expect(horizontal_overflow).to eq 0
  end

  # Ben's row is the fullest an owner gets, the paper plane and the pills, so it is the one where the answer icons would fall into groups, and a phone is where they would wrap.
  it "spaces a roster row's answer icons evenly on a phone" do
    owner, event, ben = rostered_event
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit group_event_path(event.group, event)
    open_roster

    gaps = settled.find_by_id(roster_row(ben)).evaluate_script(<<~JS)
      [...this.querySelectorAll("svg")].map(icon => icon.getBoundingClientRect()).map((rect, i, rects) => i && Math.round(rect.left - rects[i - 1].right)).slice(1)
    JS
    expect(gaps).to eq [ 20, 20, 20 ]
  end

  it "draws a roster row's icons at 20px" do
    owner, event, ben = rostered_event
    sign_in_as owner.user

    visit group_event_path(event.group, event)
    open_roster

    widths = settled.find_by_id(roster_row(ben)).evaluate_script(<<~JS)
      [...this.querySelectorAll("svg")].map(icon => icon.getBoundingClientRect().width)
    JS
    expect(widths).to all eq 20
  end

  # The tags are one block, so a phone moves them below the title together rather than leaving some beside it.
  it "puts every tag below Who’s coming? on a phone, and beside it on a wide screen" do
    owner, event, = rostered_event
    sign_in_as owner.user
    tags_below = <<~JS
      (summary => [...summary.querySelectorAll("svg")].every(icon => icon.getBoundingClientRect().top >= summary.querySelector(".font-heading").getBoundingClientRect().bottom))(document.querySelector("main summary"))
    JS

    resize_to ViewportHelper::MOBILE
    visit group_event_path(event.group, event)
    on_phone = measure(tags_below)
    resize_to [ 1280, 900 ]

    expect([ on_phone, measure(tags_below) ]).to eq [ true, false ]
  end

  # A word wider than the phone cannot wrap unless the heading lets it break, and then it pushes the Duplicate and Edit buttons beside it off the screen. Found by the styleguide drawing this Faker title.
  it "fits a long one-word name and its buttons on a phone" do
    owner = create(:member, :active, :owner)
    event = create(:event, group: owner.group, creator: owner, name: "Simpsoncalifragilisticexpiala(Annoyed Grunt)cious")
    sign_in_as owner.user
    resize_to ViewportHelper::MOBILE

    visit group_event_path(event.group, event)

    expect(page).to have_css "[aria-label='Edit']"
    expect(horizontal_overflow).to eq 0
  end

  it "draws Duplicate and Edit at 20px, 20px apart" do
    owner = create(:member, :active, :owner)
    event = create(:event, group: owner.group, creator: owner)
    sign_in_as owner.user

    visit group_event_path(event.group, event)

    expect(measure(<<~JS)).to eq [ 20, 20, 20 ]
      ((duplicate, edit) => [ duplicate.width, edit.width, Math.round(edit.left - duplicate.right) ])(...[ "Duplicate", "Edit" ].map(label => document.querySelector(`main a[aria-label='${label}'] svg`).getBoundingClientRect()))
    JS
  end

  # Which order the list is drawn in is `spec/requests/events_spec.rb`'s; that the header's press lands with the list still open is what a browser adds. Dan's maybe sorts ahead of the unanswered Ben by response, and behind him by name.
  it "sorts the list by status from its header, the list still open, with no accessibility violations" do
    owner, event, = rostered_event
    create(:registration, event:, answer: :maybe, member: create(:member, :active, group: owner.group, user: create(:user, :with_full_profile, first_name: "Dan", last_name: "Ellis")))
    sign_in_as owner.user

    visit group_event_path(event.group, event)
    open_roster(sorted_by: "Response")

    expect(page).to have_css "th[aria-sort='ascending']", text: "RESPONSE"
    expect(roster_names.index("Dan Ellis")).to be < roster_names.index("Ben Cole")
    expect(page).to be_accessible
  end

  # Which header is sorted is `spec/requests/events_spec.rb`'s; what only a browser shows is the colour each name and arrow resolves to, against probes carrying the classes the app uses elsewhere, and that the two arrows sit closer to each other than to their name.
  it "inks the running arrow in primary, mutes the other arrows and the unsorted name, and sets the arrows 8px from the name and 2px apart" do
    owner, event, = rostered_event
    sign_in_as owner.user

    visit group_event_path(event.group, event)
    open_roster

    expect(roster_header_reading).to eq("running" => true, "muted" => true, "names" => [ true, true ], "gaps" => [ 8, 2 ])
  end

  # daisyUI's table leaves its last row without the divider the others carry; the list closes on one too, so the line under it starts from a rule.
  it "draws the same divider under the last row as under the others" do
    owner, event, = rostered_event
    sign_in_as owner.user

    visit group_event_path(event.group, event)
    open_roster

    dividers = page.evaluate_script(%([ ...document.querySelectorAll("tbody tr") ].map(tr => { const s = getComputedStyle(tr.cells[0]); return [ s.borderBottomWidth, s.borderBottomStyle, s.borderBottomColor ].join(" ") })))
    expect(dividers.uniq).to eq [ dividers.first ]
    expect(dividers.first).to start_with "1px solid"
  end

  # A second press of the sorted header is what reverses it, and its glyph is what says which way the list now runs.
  it "reverses the list on a second press of the sorted header, and turns its arrow" do
    owner, event, = rostered_event
    sign_in_as owner.user

    visit group_event_path(event.group, event)
    open_roster(sorted_by: "Name")

    expect(page).to have_css "th[aria-sort='descending']", text: "NAME"
    expect(roster_names.index("Carla Duke")).to be < roster_names.index("Ben Cole")
    expect(page).to be_accessible
  end

  # A no sorts Carla among the answers, still ahead of Ben by status, where by name she would follow him.
  it "keeps the order the reader chose when an answer is given from the list" do
    owner, event, = rostered_event
    sign_in_as owner.user

    visit group_event_path(event.group, event)
    open_roster(sorted_by: "Response")
    click_button "No for Carla Duke"

    expect(page).to have_css "button[aria-label='No for Carla Duke'][aria-current='true']"
    expect(roster_names.index("Carla Duke")).to be < roster_names.index("Ben Cole")
  end

  # That the row was written is `spec/requests/registrations_spec.rb`'s; the landing is the part a
  # browser adds.
  it "answers for somebody from their row and lands back on the event" do
    owner, event, = rostered_event
    sign_in_as owner.user

    visit group_event_path(event.group, event)
    open_roster
    click_button "Maybe for Ben Cole"

    expect(page).to have_current_path group_event_path(event.group, event)
    expect(page).to have_css "button[aria-label='Maybe for Ben Cole'][aria-current='true']"
  end

  # That the request is recorded is `spec/requests/registrations/response_requests_spec.rb`'s; the landing is
  # what a browser adds.
  it "requests a response from a member never asked through their row's paper plane and lands back on the event" do
    owner, event, = rostered_event
    sign_in_as owner.user

    visit group_event_path(event.group, event)
    open_roster
    click_button "Request a response from Ben Cole"

    expect(page).to have_current_path group_event_path(event.group, event)
    expect(page).to have_css "button[aria-label='Response requested from Ben Cole']"
  end

  # WHY: #452 AC1, which flash each refusal sets is `spec/requests/registrations/response_requests_spec.rb`'s; that the info banner paints in the info colour, #185a89, rather than the error or success one is what a browser adds.
  it "says in an info banner, rather than a red alert, that a member who answered meanwhile was not asked" do
    owner, event, ben = rostered_event
    sign_in_as owner.user

    press_plane_once_answered(event, ben)

    expect(page).to have_css "#info[role='status']"
    expect(page).to paint "#info"
    expect(find_by_id("info").evaluate_script("getComputedStyle(this).color")).to eq "rgb(24, 90, 137)"
    expect(page).to be_accessible
  end

  # WHY: #452 AC3.
  it "takes the info banner away when its x is pressed" do
    owner, event, ben = rostered_event
    sign_in_as owner.user
    press_plane_once_answered(event, ben)

    within("#info") { click_button "Dismiss" }

    expect(page).to have_no_css "#info"
  end

  # WHY: #431 AC1, what the dialog says and carries is `spec/requests/events_spec.rb`'s; that the tinted plane opens it rather than posting is what a browser adds.
  it "opens the Send again dialog from a requested row's tinted plane" do
    owner, event, = rostered_event
    sign_in_as owner.user

    open_carlas_request(event)

    expect(page).to have_css "dialog[open]", text: "Ask Carla Duke again?"
    expect(page).to be_accessible
  end

  it "closes the dialog on Close without sending anything" do
    owner, event, = rostered_event
    sign_in_as owner.user
    open_carlas_request(event)
    record_what_gets_sent

    within("dialog[open]") { click_button "Close" }

    expect(page).to have_no_css "dialog[open]"
    expect(page.evaluate_script("window.sent")).to eq []
  end

  # WHY: #431 AC2. The row is asked a day before the resend, so the reopened dialog's time can only be the resend's; `travel_to` stubs the clock process-wide, so the server's thread prints it too.
  it "asks again from the dialog, lands back on the event, and the reopened dialog shows the new time" do
    owner, event, = travel_to(Time.zone.parse("2026-12-01 09:00")) { rostered_event }

    travel_to Time.zone.parse("2026-12-02 14:05") do
      sign_in_as owner.user
      open_carlas_request(event)
      within("dialog[open]") { click_button "Send again" }

      expect(page).to have_text "Carla Duke's response was requested again."
      expect(page).to have_current_path group_event_path(event.group, event)
      open_sheet { click_button "Response requested from Carla Duke" }
      expect(page).to have_css "dialog[open]", text: "The last request went out less than a minute ago (2 Dec)."
    end
  end

  # WHY: GHI-612 AC1. What the sheet says is `spec/requests/events_spec.rb`'s; that the press opens it rather than posting is what a browser adds.
  it "opens the confirm sheet from Request response for every reserved spot and sends nothing" do
    owner, event, = rostered_event
    sign_in_as owner.user
    visit group_event_path(event.group, event)
    open_roster
    page.execute_script record_turbo_submissions

    open_sheet { click_button "Request response for every reserved spot" }

    expect(page).to have_css "dialog[open]", text: "Ask 1 member for a response?"
    expect(page.evaluate_script("window.submitted")).to eq []
    expect(page).to be_accessible
  end

  # WHY: GHI-612 AC4.
  it "closes the confirm sheet on Close without sending anything" do
    owner, event, = rostered_event
    sign_in_as owner.user
    open_request_all(event)
    record_what_gets_sent

    within("dialog[open]") { click_button "Close" }

    expect(page).to have_no_css "dialog[open]"
    expect(page.evaluate_script("window.sent")).to eq []
  end

  # WHY: GHI-612 AC4.
  it "closes the confirm sheet on Escape without sending anything" do
    owner, event, = rostered_event
    sign_in_as owner.user
    open_request_all(event)
    record_what_gets_sent

    find("dialog[open]").send_keys(:escape)

    expect(page).to have_no_css "dialog[open]"
    expect(page.evaluate_script("window.sent")).to eq []
  end

  # WHY: GHI-612 AC4. A viewport corner through Ferrum's mouse, for the reasons `spec/system/confirm_sheet_spec.rb` gives on its own backdrop example.
  it "closes the confirm sheet on the backdrop without sending anything" do
    owner, event, = rostered_event
    sign_in_as owner.user
    open_request_all(event)
    expect(page).to have_css "dialog[open]"
    record_what_gets_sent

    page.driver.browser.mouse.click(x: 4, y: 4)

    expect(page).to have_no_css "dialog[open]"
    expect(page.evaluate_script("window.sent")).to eq []
  end

  # WHY: GHI-612 AC3. Ben is asked, and the member off the list stays off it.
  it "requests a response for every reserved spot from the confirm sheet and lands back on the event" do
    owner, event, = rostered_event
    sign_in_as owner.user
    open_request_all(event)

    within("dialog[open]") { click_button "Send 1 request" }

    expect(page).to have_text "1 response requested."
    expect(page).to have_current_path group_event_path(event.group, event)
    expect(page).to have_no_css "dialog[open]"
  end

  # WHY: GHI-642 AC10. Close and Send 1 request both fit half a desktop sheet's row, so they share it equally.
  it "lays the sheet's buttons side by side in equal halves on a desktop" do
    resize_to ViewportHelper::DESKTOP
    owner, event, = rostered_event
    sign_in_as owner.user
    open_request_all(event)

    layout = sheet_actions_layout

    expect(layout["lines"]).to eq 1
    expect(layout["buttons"].map(&:last).uniq.size).to eq 1
  end

  # WHY: GHI-642 AC10. On a 320px phone Request without email outgrows half the row, so the buttons stack full width, the primary on top.
  it "stacks the sheet's buttons full width, the primary on top, once a label outgrows half a phone's row" do
    resize_to [ 320, 700 ]
    owner, event, = rostered_event
    sign_in_as owner.user
    open_request_all(event)

    within("dialog[open]") { uncheck "Ask them by email" }
    layout = sheet_actions_layout

    expect(layout["buttons"].map(&:last)).to eq [ width_of("dialog[open] .modal-action") ] * 2
    expect(layout["buttons"].map(&:first).last).to eq "Close"
  end

  # WHY: GHI-642 AC2. What the sheet carries is `spec/requests/events_spec.rb`'s; which sentence and label show as the switch moves is what a browser adds.
  it "says nobody gets an email and offers Request without email once the switch is off" do
    owner, event, = rostered_event
    sign_in_as owner.user
    open_request_all(event)

    within("dialog[open]") { uncheck "Ask them by email" }

    within("dialog[open]") do
      expect(page).to have_text("Nobody gets an email.").and have_no_text("an email asking for their response")
      expect(page).to have_css ".modal-action .btn-primary", exact_text: "Request without email"
    end
  end

  # WHY: GHI-642 AC2.
  it "says each member gets an email and offers Send 1 request again once the switch is back on" do
    owner, event, = rostered_event
    sign_in_as owner.user
    open_request_all(event)

    within("dialog[open]") do
      uncheck "Ask them by email"
      check "Ask them by email"

      expect(page).to have_text("gets an email asking for their response.").and have_no_text("Nobody gets an email.")
      expect(page).to have_css ".modal-action .btn-primary", exact_text: "Send 1 request"
    end
  end

  # WHY: GHI-642, PR #644's RF4: the button's two labels differ in width, and on a phone the row's wrapping follows the primary's width, so the sheet keeps its height only while that width does not change as the switch flips.
  it "keeps the request sheet's height as the email switch flips on a phone" do
    resize_to ViewportHelper::MOBILE
    owner, event, = rostered_event
    sign_in_as owner.user
    open_request_all(event)

    on = measure("document.querySelector('dialog[open] .modal-box').offsetHeight")
    within("dialog[open]") { uncheck "Ask them by email" }

    expect(page).to have_css "dialog[open] .modal-action .btn-primary", exact_text: "Request without email"
    expect(measure("document.querySelector('dialog[open] .modal-box').offsetHeight")).to eq on
  end

  # WHY: GHI-642 AC3 and AC5. Whether anybody is emailed is `spec/requests/events/response_requests_spec.rb`'s; that the switch off in a browser posts the request without email, and that the alert's button puts the To do tab's address on the clipboard, is what a browser adds.
  it "requests without email from the sheet and copies the To do link from the alert" do
    owner, event, = rostered_event
    sign_in_as owner.user
    open_request_all(event)
    clipboard "clipboard-read", "granted"

    request_without_email
    within("#to_do") { click_button "Copy the To do link" }

    expect(page).to have_css "#to_do", text: "1 response requested. Nobody was emailed, so share the To do link instead."
    expect(page).to have_button "Link copied"
    expect(page.evaluate_async_script("navigator.clipboard.readText().then(arguments[0])")).to eq "#{page.evaluate_script("location.origin")}/groups/#{event.group.id}/events?scope=to_do"
  end

  # WHY: GHI-642, the owner's order on PR #644: one action in an alert spans it on a phone, as the sheets' buttons do.
  it "spans the alert's copy button across the alert on a phone" do
    resize_to ViewportHelper::MOBILE
    owner, event, = rostered_event
    sign_in_as owner.user
    open_request_all(event)

    request_without_email
    button, column = copy_button_widths

    expect(button).to eq column
  end

  # WHY: GHI-642, the owner's order on PR #644: beside the text on a wider screen, the alert's one action keeps its own width.
  it "keeps the alert's copy button at its own width on a desktop" do
    resize_to ViewportHelper::DESKTOP
    owner, event, = rostered_event
    sign_in_as owner.user
    open_request_all(event)

    request_without_email
    button, column = copy_button_widths

    expect(button).to be < column / 2
  end

  # WHY: GHI-642, the owner's order on PR #644: the email switch shows on in the theme's success green, as most switches show on in green, and off in the neutral outline every switch keeps, never red.
  it "paints the email switch success green when on and the neutral outline when off" do
    owner, event, = rostered_event
    sign_in_as owner.user
    open_request_all(event)

    expect(email_switch_colour("var(--color-success)")).to eq [ true, true ]
    within("dialog[open]") { uncheck "Ask them by email" }
    expect(email_switch_colour("color-mix(in oklab, var(--color-base-content) 50%, #0000)")).to eq [ false, true ]
  end

  # WHY: PR #644's RF14. The To do alert draws no address to select, so a refused copy points at the tab rather than at a link, unlike the app's other copy buttons.
  it "points at the To do tab when the browser refuses the alert's copy" do
    owner, event, = rostered_event
    sign_in_as owner.user
    open_request_all(event)

    request_without_email
    clipboard "clipboard-write", "denied"
    within("#to_do") { click_button "Copy the To do link" }

    expect(page).to have_css "#to_do [role='status']:not(.sr-only)", text: "Couldn't copy. Open To do and copy its address yourself."
  end

  # WHY: GHI-642 AC9.
  it "has no accessibility violations with the switch's sheet open, in organic" do
    prefer_colour_scheme :light
    owner, event, = rostered_event
    sign_in_as owner.user

    open_request_all(event)

    expect(page).to have_css "dialog[open]"
    expect(page).to be_accessible
    expect(rendered_colour_scheme).to eq "light"
  end

  # WHY: GHI-642 AC9.
  it "has no accessibility violations with the switch's sheet open, in organic-dark" do
    prefer_colour_scheme :dark
    owner, event, = rostered_event
    sign_in_as owner.user

    open_request_all(event)

    expect(page).to have_css "dialog[open]"
    expect(page).to be_accessible
    expect(rendered_colour_scheme).to eq "dark"
  end

  # WHY: GHI-642 AC9.
  it "has no accessibility violations with the alert after a request without email, in organic" do
    prefer_colour_scheme :light
    owner, event, = rostered_event
    sign_in_as owner.user
    open_request_all(event)

    request_without_email

    expect(page).to have_css "#to_do"
    expect(page).to be_accessible
    expect(rendered_colour_scheme).to eq "light"
  end

  # WHY: GHI-642 AC9.
  it "has no accessibility violations with the alert after a request without email, in organic-dark" do
    prefer_colour_scheme :dark
    owner, event, = rostered_event
    sign_in_as owner.user
    open_request_all(event)

    request_without_email

    expect(page).to have_css "#to_do"
    expect(page).to be_accessible
    expect(rendered_colour_scheme).to eq "dark"
  end

  it "reserves a spot for every active member off the list and lands back on the event" do
    owner, event, = rostered_event
    sign_in_as owner.user

    visit group_event_path(event.group, event)
    open_roster
    expect(text_contrast("form[action$='/reservation'] .btn")).to be >= ContrastHelper::WCAG_AA
    click_button "Reserve a spot for every active member"

    expect(page).to have_current_path group_event_path(event.group, event)
    expect(page).to have_text "1 spot reserved."
  end

  # WHY: GHI-584 AC3. The widest roster row, 576px, holds both buttons at an equal share, half of it each less the 8px gap, Reserve first.
  it "shares one line equally between the list filling buttons on a desktop, Reserve first, in light" do
    owner, event, = rostered_event
    sign_in_as owner.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::DESKTOP

    visit group_event_path(event.group, event)
    open_roster

    expect(rendered_colour_scheme).to eq "light"
    expect(list_filling_layout(event)).to eq({ "buttons" => [ [ "Reserve a spot for every active member", 284 ], [ "Request response for every reserved spot", 284 ] ], "lines" => 1 })
    expect(list_filling_buttons(event).map { border_contrast(it) }).to all be >= ContrastHelper::WCAG_NON_TEXT
  end

  it "shares one line equally between the list filling buttons on a desktop, Reserve first, in dark" do
    owner, event, = rostered_event
    sign_in_as owner.user
    prefer_colour_scheme :dark
    resize_to ViewportHelper::DESKTOP

    visit group_event_path(event.group, event)
    open_roster

    expect(rendered_colour_scheme).to eq "dark"
    expect(list_filling_layout(event)).to eq({ "buttons" => [ [ "Reserve a spot for every active member", 284 ], [ "Request response for every reserved spot", 284 ] ], "lines" => 1 })
    expect(list_filling_buttons(event).map { border_contrast(it) }).to all be >= ContrastHelper::WCAG_NON_TEXT
  end

  # WHY: GHI-584 AC3. A phone's 326px roster row is too narrow for two equal shares, so the buttons stack at its full width, Reserve on top.
  it "stacks the list filling buttons full width on a phone, Reserve on top, in light" do
    owner, event, = rostered_event
    sign_in_as owner.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit group_event_path(event.group, event)
    open_roster

    expect(rendered_colour_scheme).to eq "light"
    expect(list_filling_layout(event)).to eq({ "buttons" => [ [ "Reserve a spot for every active member", 326 ], [ "Request response for every reserved spot", 326 ] ], "lines" => 2 })
  end

  it "stacks the list filling buttons full width on a phone, Reserve on top, in dark" do
    owner, event, = rostered_event
    sign_in_as owner.user
    prefer_colour_scheme :dark
    resize_to ViewportHelper::MOBILE

    visit group_event_path(event.group, event)
    open_roster

    expect(rendered_colour_scheme).to eq "dark"
    expect(list_filling_layout(event)).to eq({ "buttons" => [ [ "Reserve a spot for every active member", 326 ], [ "Request response for every reserved spot", 326 ] ], "lines" => 2 })
  end

  # WHY: GHI-584 AC3. A label on one line keeps the button at the 32px of every small button, the floor its growing height never drops below.
  it "keeps the list filling buttons 32px tall while their labels fit one line" do
    owner, event, = rostered_event
    sign_in_as owner.user
    resize_to ViewportHelper::DESKTOP

    visit group_event_path(event.group, event)
    open_roster

    expect(list_filling_buttons(event).map { |selector| settled.find(selector).evaluate_script("Math.round(this.getBoundingClientRect().height)") }).to eq [ 32, 32 ]
  end

  # WHY: GHI-584 AC3. A 320px phone leaves a 256px roster row, narrower than either label, so each label wraps onto two lines and its button grows to hold them: the label sits 7px inside it above and below, its padding, border and leading, where a button held to one line's height presses both lines flush against its edges.
  it "grows each list filling button to hold its label on two lines on a 320px phone" do
    owner, event, = rostered_event
    sign_in_as owner.user
    resize_to [ 320, 800 ]

    visit group_event_path(event.group, event)
    open_roster

    insets = list_filling_buttons(event).map { |selector| settled.find(selector).evaluate_script(<<~JS) }
      ((button, label) => [ Math.round(label.top - button.top), Math.round(button.bottom - label.bottom) ])(this.getBoundingClientRect(), (range => { range.selectNodeContents([ ...this.childNodes ].findLast(node => node.textContent.trim())); return range.getBoundingClientRect() })(document.createRange()))
    JS
    expect(insets).to eq [ [ 7, 7 ], [ 7, 7 ] ]
  end

  # WHY: GHI-604 AC2 and GHI-638 AC3. Which member is offered the button is `spec/requests/events_spec.rb`'s; that the press confirmed in its sheet lands back on the event screen with its count is what a browser adds.
  it "requests a response from every active member of an empty list from the confirm sheet and lands back on the event" do
    owner, event = empty_listed_event
    sign_in_as owner.user

    visit group_event_path(event.group, event)
    open_roster
    expect(page).to be_accessible
    expect(text_contrast(request_from_all_active_members(event))).to be >= ContrastHelper::WCAG_AA
    open_sheet { click_button "Request response from all active members" }
    within("dialog[open]") { click_button "Send 2 requests" }

    expect(page).to have_current_path group_event_path(event.group, event)
    expect(page).to have_text "2 responses requested."
  end

  # WHY: GHI-638 AC1. What the sheet says is `spec/requests/events_spec.rb`'s; that the press opens it rather than posting is what a browser adds.
  it "opens the confirm sheet from Request response from all active members and sends nothing" do
    owner, event = empty_listed_event
    sign_in_as owner.user
    visit group_event_path(event.group, event)
    open_roster
    page.execute_script record_turbo_submissions

    open_sheet { click_button "Request response from all active members" }

    expect(page).to have_css "dialog[open]", text: "Ask 2 members for a response?"
    expect(page.evaluate_script("window.submitted")).to eq []
    expect(page).to be_accessible
  end

  # WHY: GHI-638 AC4.
  it "closes the empty list's confirm sheet on Close without sending anything" do
    owner, event = empty_listed_event
    sign_in_as owner.user
    open_request_from_all(event)
    record_what_gets_sent

    within("dialog[open]") { click_button "Close" }

    expect(page).to have_no_css "dialog[open]"
    expect(page.evaluate_script("window.sent")).to eq []
  end

  # WHY: GHI-638 AC4.
  it "closes the empty list's confirm sheet on Escape without sending anything" do
    owner, event = empty_listed_event
    sign_in_as owner.user
    open_request_from_all(event)
    record_what_gets_sent

    find("dialog[open]").send_keys(:escape)

    expect(page).to have_no_css "dialog[open]"
    expect(page.evaluate_script("window.sent")).to eq []
  end

  # WHY: GHI-638 AC4. A viewport corner through Ferrum's mouse, for the reasons `spec/system/confirm_sheet_spec.rb` gives on its own backdrop example.
  it "closes the empty list's confirm sheet on the backdrop without sending anything" do
    owner, event = empty_listed_event
    sign_in_as owner.user
    open_request_from_all(event)
    expect(page).to have_css "dialog[open]"
    record_what_gets_sent

    page.driver.browser.mouse.click(x: 4, y: 4)

    expect(page).to have_no_css "dialog[open]"
    expect(page.evaluate_script("window.sent")).to eq []
  end

  # WHY: GHI-604 AC1. An empty list's pair shares the widest roster row as #584's pair does, Reserve first, each label on one line at the 32px of every small button.
  it "shares one line equally between an empty list's buttons on a desktop, Reserve first, in light" do
    owner, event = empty_listed_event
    sign_in_as owner.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::DESKTOP

    visit group_event_path(event.group, event)
    open_roster

    expect(rendered_colour_scheme).to eq "light"
    expect(list_filling_layout(event, empty_list_filling_buttons(event))).to eq({ "buttons" => [ [ "Reserve a spot for every active member", 284 ], [ "Request response from all active members", 284 ] ], "lines" => 1 })
    expect(empty_list_filling_buttons(event).map { |selector| settled.find(selector).evaluate_script("Math.round(this.getBoundingClientRect().height)") }).to eq [ 32, 32 ]
    expect(empty_list_filling_buttons(event).map { border_contrast(it) }).to all be >= ContrastHelper::WCAG_NON_TEXT
  end

  it "shares one line equally between an empty list's buttons on a desktop, Reserve first, in dark" do
    owner, event = empty_listed_event
    sign_in_as owner.user
    prefer_colour_scheme :dark
    resize_to ViewportHelper::DESKTOP

    visit group_event_path(event.group, event)
    open_roster

    expect(rendered_colour_scheme).to eq "dark"
    expect(list_filling_layout(event, empty_list_filling_buttons(event))).to eq({ "buttons" => [ [ "Reserve a spot for every active member", 284 ], [ "Request response from all active members", 284 ] ], "lines" => 1 })
    expect(empty_list_filling_buttons(event).map { border_contrast(it) }).to all be >= ContrastHelper::WCAG_NON_TEXT
  end

  # WHY: GHI-604 AC1. A phone stacks an empty list's pair at the roster row's full width, Reserve on top.
  it "stacks an empty list's buttons full width on a phone, Reserve on top, in light" do
    owner, event = empty_listed_event
    sign_in_as owner.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit group_event_path(event.group, event)
    open_roster

    expect(rendered_colour_scheme).to eq "light"
    expect(list_filling_layout(event, empty_list_filling_buttons(event))).to eq({ "buttons" => [ [ "Reserve a spot for every active member", 326 ], [ "Request response from all active members", 326 ] ], "lines" => 2 })
  end

  it "stacks an empty list's buttons full width on a phone, Reserve on top, in dark" do
    owner, event = empty_listed_event
    sign_in_as owner.user
    prefer_colour_scheme :dark
    resize_to ViewportHelper::MOBILE

    visit group_event_path(event.group, event)
    open_roster

    expect(rendered_colour_scheme).to eq "dark"
    expect(list_filling_layout(event, empty_list_filling_buttons(event))).to eq({ "buttons" => [ [ "Reserve a spot for every active member", 326 ], [ "Request response from all active members", 326 ] ], "lines" => 2 })
  end

  it "sets Who’s coming as a 16px heading" do
    owner, event, = rostered_event
    sign_in_as owner.user

    visit group_event_path(event.group, event)

    heading = find("summary > span", text: "Who’s coming").evaluate_script("[getComputedStyle(this).fontFamily, getComputedStyle(this).fontSize]")
    expect(heading).to match [ a_string_starting_with("Alegreya"), "16px" ]
  end

  # The theme's status colours, a tag's icon and number with no badge around them: yes in success, maybe in warning, no in error, and unanswered in the page's ink.
  # WHY: GHI-729 AC6.
  it "colours each tally tag in its status colour" do
    owner, event, = rostered_event
    sign_in_as owner.user

    visit group_event_path(event.group, event)

    inks = [ "yes", "maybe", "no", "unanswered" ].map { find("summary [aria-label='#{it}']").evaluate_script("getComputedStyle(this.parentElement).color") }
    expect(inks).to eq [ "rgb(29, 102, 38)", "rgb(103, 83, 1)", "rgb(151, 38, 34)", "rgb(32, 30, 29)" ]
  end

  # The page's ink at 60%: quieter than the words beside it, still clear of the 3:1 an icon needs.
  it "draws a fact's icon quieter than its words, yet at 3:1" do
    owner, event, = rostered_event
    sign_in_as owner.user

    visit group_event_path(event.group, event)

    fact = "##{ActionView::RecordIdentifier.dom_id(event)} > p:nth-of-type(2)"
    expect([ text_contrast("#{fact} svg"), text_contrast(fact) ]).to match [ be_between(3, 6), be > 10 ]
  end

  it "sets a fact's icon 6px from its words" do
    owner, event, = rostered_event
    sign_in_as owner.user

    visit group_event_path(event.group, event)

    gap = settled.find("##{ActionView::RecordIdentifier.dom_id(event)} > p:nth-of-type(2) svg").evaluate_script(<<~JS)
      (svg => { const words = document.createRange(); words.selectNodeContents(svg.nextSibling); return words.getBoundingClientRect().left - svg.getBoundingClientRect().right })(this)
    JS
    expect(gap).to be_within(0.5).of(6)
  end

  it "draws a fact's icon at 16px" do
    owner, event, = rostered_event
    sign_in_as owner.user

    visit group_event_path(event.group, event)

    expect(settled.find("##{ActionView::RecordIdentifier.dom_id(event)} > p:nth-of-type(2) svg").evaluate_script("this.getBoundingClientRect().width")).to eq 16
  end

  it "spaces the heading from the first tag as the tags are spaced from each other" do
    owner, event, = rostered_event
    sign_in_as owner.user

    visit group_event_path(event.group, event)

    gaps = measure(<<~JS)
      (([ heading, yes, maybe ]) => [ yes.getBoundingClientRect().left - heading.getBoundingClientRect().right, maybe.getBoundingClientRect().left - yes.getBoundingClientRect().right ])([ document.querySelector("summary > span.font-heading"), ...[ "yes", "maybe" ].map(label => document.querySelector(`summary [aria-label='${label}']`).parentElement) ])
    JS
    expect(gaps.first).to be_within(0.5).of(gaps.last)
  end

  it "lands on the edit form from the pencil" do
    owner, event, = rostered_event
    sign_in_as owner.user

    visit group_event_path(event.group, event)
    click_link "Edit"

    expect(page).to have_current_path edit_group_event_path(event.group, event)
  end

  # WHY: GHI-558 AC2. The press is read with the pointer slid off while held, so it is the press's tint alone set against the hover's.
  it "tints an answer button alike when pointed at and when pressed, in light" do
    owner, event, = rostered_event
    use_a_mouse
    sign_in_as owner.user
    prefer_colour_scheme :light

    visit group_event_path(event.group, event)
    open_roster
    _, hovered, pressed = faces_at_rest_pointed_at_and_pressed(answer("No", owner))

    expect(page).to paint answer("No", owner)
    expect(pressed).to eq hovered
    let_go_elsewhere
  end

  # WHY: GHI-558 AC2.
  it "tints an answer button alike when pointed at and when pressed, in dark" do
    owner, event, = rostered_event
    use_a_mouse
    sign_in_as owner.user
    prefer_colour_scheme :dark

    visit group_event_path(event.group, event)
    open_roster
    _, hovered, pressed = faces_at_rest_pointed_at_and_pressed(answer("No", owner))

    expect(page).to paint answer("No", owner)
    expect(pressed).to eq hovered
    let_go_elsewhere
  end

  # WHY: GHI-558 AC2. A ghost button's tint is translucent, so a border in the same tint would lay it twice around the edge.
  it "tints a pointed-at ghost button edge to edge, with no rim" do
    owner, event, = rostered_event
    use_a_mouse
    sign_in_as owner.user
    prefer_colour_scheme :light

    visit group_event_path(event.group, event)
    point_at "a[aria-label='Edit']"

    expect(rim("a[aria-label='Edit']")).to eq face("a[aria-label='Edit']")
  end

  # WHY: GHI-558 AC1. The same edge under a finger, where nothing hovers and the press rule clears the border alone.
  it "tints a pressed ghost button edge to edge, with no rim" do
    owner, event, = rostered_event
    sign_in_as owner.user
    prefer_colour_scheme :light

    visit group_event_path(event.group, event)
    pressed = face_pressed("a[aria-label='Edit']")

    expect(rim("a[aria-label='Edit']")).to eq pressed
    let_go_elsewhere
  end

  # WHY: GHI-558 N5. The current answer clears its fill with `not-hover:bg-transparent`, which holds for good where nothing can hover, and daisyUI's own press skips an `aria-current` button.
  it "tints the current answer while a finger is on it" do
    owner, event, = rostered_event
    sign_in_as owner.user
    prefer_colour_scheme :light

    visit group_event_path(event.group, event)
    open_roster
    face_pressed(answer("Yes", owner))

    expect(page).to paint answer("Yes", owner)
    let_go_elsewhere
  end

  # WHY: GHI-558 AC1. Each lit answer in its status colour, read on its tinted face.
  it "keeps a lit answer's glyph at 3:1 on its tint, in light" do
    owner, event, ben, carla = answered_event
    use_a_mouse
    sign_in_as owner.user
    prefer_colour_scheme :light

    visit group_event_path(event.group, event)
    open_roster

    expect(tinted_glyph_contrast(answer("Yes", owner))).to be >= ContrastHelper::WCAG_NON_TEXT
    expect(tinted_glyph_contrast(answer("No", ben))).to be >= ContrastHelper::WCAG_NON_TEXT
    expect(tinted_glyph_contrast(answer("Maybe", carla))).to be >= ContrastHelper::WCAG_NON_TEXT
  end

  # WHY: GHI-558 AC1.
  it "keeps a lit answer's glyph at 3:1 on its tint, in dark" do
    owner, event, ben, carla = answered_event
    use_a_mouse
    sign_in_as owner.user
    prefer_colour_scheme :dark

    visit group_event_path(event.group, event)
    open_roster

    expect(tinted_glyph_contrast(answer("Yes", owner))).to be >= ContrastHelper::WCAG_NON_TEXT
    expect(tinted_glyph_contrast(answer("No", ben))).to be >= ContrastHelper::WCAG_NON_TEXT
    expect(tinted_glyph_contrast(answer("Maybe", carla))).to be >= ContrastHelper::WCAG_NON_TEXT
  end

  # WHY: GHI-558 AC1. A muted answer, the requested row's info plane and the header's primary Edit, each read on its tinted face.
  it "keeps a muted answer's, a plane's and Edit's glyphs at 3:1 on their tint, in light" do
    owner, event, *, dan = answered_event
    use_a_mouse
    sign_in_as owner.user
    prefer_colour_scheme :light

    visit group_event_path(event.group, event)
    open_roster

    expect(tinted_glyph_contrast(answer("No", owner))).to be >= ContrastHelper::WCAG_NON_TEXT
    expect(tinted_glyph_contrast(%([aria-label="Response requested from #{dan.full_name}"]))).to be >= ContrastHelper::WCAG_NON_TEXT
    expect(tinted_glyph_contrast("a[aria-label='Edit']")).to be >= ContrastHelper::WCAG_NON_TEXT
  end

  # WHY: GHI-558 AC1.
  it "keeps a muted answer's, a plane's and Edit's glyphs at 3:1 on their tint, in dark" do
    owner, event, *, dan = answered_event
    use_a_mouse
    sign_in_as owner.user
    prefer_colour_scheme :dark

    visit group_event_path(event.group, event)
    open_roster

    expect(tinted_glyph_contrast(answer("No", owner))).to be >= ContrastHelper::WCAG_NON_TEXT
    expect(tinted_glyph_contrast(%([aria-label="Response requested from #{dan.full_name}"]))).to be >= ContrastHelper::WCAG_NON_TEXT
    expect(tinted_glyph_contrast("a[aria-label='Edit']")).to be >= ContrastHelper::WCAG_NON_TEXT
  end

  # WHY: GHI-563 AC1. daisyUI's own press skips an `aria-current` button, so the chosen answer showed nothing under a finger; it steps at least as far as an answer not chosen does.
  it "tints the chosen answer as visibly as one not chosen while a finger is on it, in light" do
    owner, event, = rostered_event
    sign_in_as owner.user
    prefer_colour_scheme :light

    visit group_event_path(event.group, event)

    expect(press_step(own_answer("Yes"))).to be >= press_step(own_answer("No"))
  end

  # WHY: GHI-563 AC1.
  it "tints the chosen answer as visibly as one not chosen while a finger is on it, in dark" do
    owner, event, = rostered_event
    sign_in_as owner.user
    prefer_colour_scheme :dark

    visit group_event_path(event.group, event)

    expect(press_step(own_answer("Yes"))).to be >= press_step(own_answer("No"))
  end

  # WHY: GHI-563 AC2. Each answer is pressed with Yes, Maybe and No chosen in turn, so it is read chosen once and not chosen twice: its label against the 4.5:1 of text and its icon against the 3:1 of a glyph.
  it "keeps every answer readable on its pressed face with Yes chosen, in light" do
    owner, event, = rostered_event
    event.registration_for(owner).update!(answer: :yes)
    sign_in_as owner.user
    prefer_colour_scheme :light

    visit group_event_path(event.group, event)

    expect(pressed_contrasts).to all(satisfy { |_, (label, icon)| label >= ContrastHelper::WCAG_AA && icon >= ContrastHelper::WCAG_NON_TEXT })
  end

  # WHY: GHI-563 AC2.
  it "keeps every answer readable on its pressed face with Maybe chosen, in light" do
    owner, event, = rostered_event
    event.registration_for(owner).update!(answer: :maybe)
    sign_in_as owner.user
    prefer_colour_scheme :light

    visit group_event_path(event.group, event)

    expect(pressed_contrasts).to all(satisfy { |_, (label, icon)| label >= ContrastHelper::WCAG_AA && icon >= ContrastHelper::WCAG_NON_TEXT })
  end

  # WHY: GHI-563 AC2.
  it "keeps every answer readable on its pressed face with No chosen, in light" do
    owner, event, = rostered_event
    event.registration_for(owner).update!(answer: :no)
    sign_in_as owner.user
    prefer_colour_scheme :light

    visit group_event_path(event.group, event)

    expect(pressed_contrasts).to all(satisfy { |_, (label, icon)| label >= ContrastHelper::WCAG_AA && icon >= ContrastHelper::WCAG_NON_TEXT })
  end

  # WHY: GHI-563 AC2.
  it "keeps every answer readable on its pressed face with Yes chosen, in dark" do
    owner, event, = rostered_event
    event.registration_for(owner).update!(answer: :yes)
    sign_in_as owner.user
    prefer_colour_scheme :dark

    visit group_event_path(event.group, event)

    expect(pressed_contrasts).to all(satisfy { |_, (label, icon)| label >= ContrastHelper::WCAG_AA && icon >= ContrastHelper::WCAG_NON_TEXT })
  end

  # WHY: GHI-563 AC2.
  it "keeps every answer readable on its pressed face with Maybe chosen, in dark" do
    owner, event, = rostered_event
    event.registration_for(owner).update!(answer: :maybe)
    sign_in_as owner.user
    prefer_colour_scheme :dark

    visit group_event_path(event.group, event)

    expect(pressed_contrasts).to all(satisfy { |_, (label, icon)| label >= ContrastHelper::WCAG_AA && icon >= ContrastHelper::WCAG_NON_TEXT })
  end

  # WHY: GHI-563 AC2.
  it "keeps every answer readable on its pressed face with No chosen, in dark" do
    owner, event, = rostered_event
    event.registration_for(owner).update!(answer: :no)
    sign_in_as owner.user
    prefer_colour_scheme :dark

    visit group_event_path(event.group, event)

    expect(pressed_contrasts).to all(satisfy { |_, (label, icon)| label >= ContrastHelper::WCAG_AA && icon >= ContrastHelper::WCAG_NON_TEXT })
  end

  # WHY: GHI-563 N3. The answer buttons share the icon buttons' tint, so where a pointer hovers, the chosen answer and one not chosen each paint the face they paint pressed.
  it "tints an answer of one's own alike when pointed at and when pressed" do
    owner, event, = rostered_event
    use_a_mouse
    sign_in_as owner.user
    prefer_colour_scheme :light

    visit group_event_path(event.group, event)
    faces = %w[ Yes No ].map { hovered_and_pressed(own_answer(it)) }

    expect(faces.map(&:last)).to eq faces.map(&:first)
  end

  # WHY: GHI-563 N2. Turbo disables the pressed answer while it saves, which daisyUI drew faded; the save is held so the busy answer can be read.
  it "keeps a saving answer on its pressed face, its label readable, until the answer lands" do
    owner, event, = rostered_event
    sign_in_as owner.user
    prefer_colour_scheme :light

    visit group_event_path(event.group, event)
    pressed = hovered_and_pressed(own_answer("No")).last
    held = answer_held("No")

    expect(page).to have_css "form[aria-busy] > .answer-button:disabled", exact_text: "No"
    expect([ face(own_answer("No")), label_contrast(own_answer("No")) >= ContrastHelper::WCAG_AA ]).to eq [ pressed, true ]
    release(held)
    expect(page).to have_css ".answer-button[aria-current='true']", exact_text: "No"
  end

  # WHY: GHI-646 AC1. daisyUI fills a pointed-at outline button and paints its edge in that fill, so the rim at rest is what the pointed-at rim is held to. The face is base-content at 8% over the card's base-200, blended by hand from the theme's hexes.
  it "tints a pointed-at outline button's face and keeps its outline, in light" do
    owner, event, = rostered_event
    use_a_mouse
    sign_in_as owner.user
    prefer_colour_scheme :light

    visit group_event_path(event.group, event)
    open_roster
    at_rest = rim(reserve_every_active_member(event))
    point_at reserve_every_active_member(event)

    expect(face(reserve_every_active_member(event))).to match [ be_within(1).of(219), be_within(1).of(206), be_within(1).of(184), 255 ]
    expect(rim(reserve_every_active_member(event))).to eq at_rest
  end

  # WHY: GHI-646 AC1.
  it "tints a pointed-at outline button's face and keeps its outline, in dark" do
    owner, event, = rostered_event
    use_a_mouse
    sign_in_as owner.user
    prefer_colour_scheme :dark

    visit group_event_path(event.group, event)
    open_roster
    at_rest = rim(reserve_every_active_member(event))
    point_at reserve_every_active_member(event)

    expect(face(reserve_every_active_member(event))).to match [ be_within(1).of(85), be_within(1).of(80), be_within(1).of(70), 255 ]
    expect(rim(reserve_every_active_member(event))).to eq at_rest
  end

  # WHY: GHI-646 AC2. Pressed with the pointer still on it, so the press has to win over the hover it also matches.
  it "deepens a pressed outline button's tint and keeps its outline, in light" do
    owner, event, = rostered_event
    use_a_mouse
    sign_in_as owner.user
    prefer_colour_scheme :light

    visit group_event_path(event.group, event)
    open_roster
    at_rest = rim(reserve_every_active_member(event))

    expect(face_pressed(reserve_every_active_member(event))).to match [ be_within(1).of(211), be_within(1).of(198), be_within(1).of(177), 255 ]
    expect(rim(reserve_every_active_member(event))).to eq at_rest
    let_go_elsewhere
  end

  # WHY: GHI-646 AC2.
  it "deepens a pressed outline button's tint and keeps its outline, in dark" do
    owner, event, = rostered_event
    use_a_mouse
    sign_in_as owner.user
    prefer_colour_scheme :dark

    visit group_event_path(event.group, event)
    open_roster
    at_rest = rim(reserve_every_active_member(event))

    expect(face_pressed(reserve_every_active_member(event))).to match [ be_within(1).of(92), be_within(1).of(87), be_within(1).of(78), 255 ]
    expect(rim(reserve_every_active_member(event))).to eq at_rest
    let_go_elsewhere
  end

  # WHY: GHI-646 AC2. Under a finger, where nothing hovers.
  it "deepens an outline button's tint while a finger is on it and keeps its outline" do
    owner, event, = rostered_event
    sign_in_as owner.user
    prefer_colour_scheme :light

    visit group_event_path(event.group, event)
    open_roster
    at_rest = rim(reserve_every_active_member(event))

    expect(face_pressed(reserve_every_active_member(event))).to match [ be_within(1).of(211), be_within(1).of(198), be_within(1).of(177), 255 ]
    expect(rim(reserve_every_active_member(event))).to eq at_rest
    let_go_elsewhere
  end

  # WHY: GHI-646 AC3. Side by side, a pointed-at button whose edge melts into its fill reads as another kind of button than its neighbour.
  it "keeps both list filling buttons outlined alike while one is pointed at" do
    owner, event, = rostered_event
    use_a_mouse
    sign_in_as owner.user
    prefer_colour_scheme :light

    visit group_event_path(event.group, event)
    open_roster
    at_rest = rim(request_every_reserved_spot(event))
    point_at reserve_every_active_member(event)

    expect([ rim(reserve_every_active_member(event)), rim(request_every_reserved_spot(event)) ]).to eq [ at_rest, at_rest ]
  end

  # WHY: GHI-646 AC4, on the card's base-200.
  it "keeps a pointed-at and a pressed outline button's label at AA, in light" do
    owner, event, = rostered_event
    use_a_mouse
    sign_in_as owner.user
    prefer_colour_scheme :light

    visit group_event_path(event.group, event)
    open_roster

    expect(tinted_label_contrasts(reserve_every_active_member(event))).to all be >= ContrastHelper::WCAG_AA
    let_go_elsewhere
  end

  # WHY: GHI-646 AC4.
  it "keeps a pointed-at and a pressed outline button's label at AA, in dark" do
    owner, event, = rostered_event
    use_a_mouse
    sign_in_as owner.user
    prefer_colour_scheme :dark

    visit group_event_path(event.group, event)
    open_roster

    expect(tinted_label_contrasts(reserve_every_active_member(event))).to all be >= ContrastHelper::WCAG_AA
    let_go_elsewhere
  end

  # WHY: GHI-676 AC4. The list belongs to the history entry that opened the event from it, so the same event opened from the home in a later visit has none.
  it "points the chevron at the events list's root for an event opened from the group's home" do
    member = create(:member, :active)
    event = create(:event, group: member.group, creator: member, name: "Concert", category: :gig, status: :confirmed, starts_at: Time.utc(2030, 1, 5, 18), ends_at: Time.utc(2030, 1, 5, 19))
    sign_in_as member.user

    visit group_events_path(member.group, category: [ "gig" ])
    settled.click_link "Concert"
    visit group_path(member.group)
    settled.click_link "Concert"
    expect(page).to have_current_path group_event_path(member.group, event)
    settled.click_link "Back"

    expect(page).to have_current_path group_events_path(member.group)
  end

  # WHY: GHI-676 AC4. Turbo caches the event's snapshot by its URL, so Back to an opening from the home restores the page the later opening from To do left, chevron included.
  it "points the chevron at the events list's root on Back to an event opened from the group's home before it was opened from a list" do
    member = create(:member, :active)
    event = create(:event, group: member.group, creator: member, name: "Concert", category: :gig, status: :confirmed, starts_at: Time.utc(2030, 1, 5, 18), ends_at: Time.utc(2030, 1, 5, 19))
    create(:registration, event:, member:, answer: :unanswered)
    sign_in_as member.user

    visit group_path(member.group)
    settled.click_link "Concert"
    reopen_from_to_do_and_go_back "Concert"

    expect(page).to have_link("Back", href: group_events_path(member.group))
  end

  # WHY: GHI-676 AC1. A visit in the same tab starts Turbo's history indexes again, so a member opened from it lands on the index the event holds, and Back into the event has to read the event's own list.
  it "returns the chevron to the events list on Back across a later visit that opened a member" do
    owner = create(:member, :active, :owner)
    create(:event, group: owner.group, creator: owner, name: "Concert", starts_at: Time.utc(2030, 1, 5, 18), ends_at: Time.utc(2030, 1, 5, 19))
    create(:member, :active, group: owner.group, user: create(:user, :with_full_profile, first_name: "Ben", last_name: "Cole"))
    sign_in_as owner.user

    visit group_events_path(owner.group, category: [ "other" ])
    settled.click_link "Concert"
    open_in_a_later_visit_and_go_back group_members_path(owner.group), "Ben Cole", back_to: group_event_path(owner.group, Event.sole)

    expect(page).to have_link("Back", href: /category/)
  end

  # WHY: GHI-676 AC1. A later visit in the same tab counts Turbo's history indexes again, so the same event opened there from another list must not take the place of the first opening's list.
  it "returns the chevron to its own list on Back across a later visit that opened it from another" do
    member = create(:member, :active)
    event = create(:event, group: member.group, creator: member, name: "Concert", starts_at: Time.utc(2030, 1, 5, 18), ends_at: Time.utc(2030, 1, 5, 19))
    sign_in_as member.user

    visit group_events_path(member.group, category: [ "other" ])
    settled.click_link "Concert"
    open_in_a_later_visit_and_go_back group_events_path(member.group), "Concert", back_to: group_event_path(member.group, event)

    expect(page).to have_link("Back", href: /category/)
  end

  # WHY: GHI-676 AC4. The list the event was opened from belongs to that history entry, so a fresh visit to the same event starts with none.
  it "points the chevron at the events list's root on a fresh visit to an event opened from the list before" do
    member = create(:member, :active)
    event = create(:event, group: member.group, creator: member, name: "Gig", starts_at: Time.utc(2030, 1, 5, 18), ends_at: Time.utc(2030, 1, 5, 19))
    sign_in_as member.user

    visit group_events_path(member.group, category: [ "other" ])
    settled.click_link "Gig"
    expect(page).to have_current_path group_event_path(member.group, event)
    visit group_event_path(member.group, event)
    settled.click_link "Back"

    expect(page).to have_current_path group_events_path(member.group)
  end

  # Visits a list afresh, opens a row from it, then goes Back into the screen before that visit and reloads it, as a Back the browser could not serve from its back-forward cache does.
  def open_in_a_later_visit_and_go_back(list, name, back_to:)
    visit list
    settled.click_link name
    expect(page).to have_link("Back", href: /#{Regexp.escape(list)}\z/)
    settled.go_back
    settled.go_back
    expect(page).to have_current_path(back_to)
    settled.refresh
  end

  # Opens the event again from To do, then goes Back to the opening before, which Turbo restores from the snapshot the second opening left.
  def reopen_from_to_do_and_go_back(name)
    settled.click_link "Events"
    settled.click_link "To do"
    settled.click_link name
    expect(page).to have_link("Back", href: /scope=to_do/)
    settled.go_back
    settled.go_back
    settled.go_back
  end

  # Pointed at, so the glyph is read on the face the tint gives it.
  def tinted_glyph_contrast(button)
    point_at button
    face(button)
    glyph_contrast(button)
  end

  # One of the reader's own answer buttons, by its place in the row, since each sits alone in its form.
  def own_answer(verb)
    "form:nth-child(#{%w[ Yes Maybe No ].index(verb) + 1}) > .answer-button"
  end

  # The face pointed at and the face pressed, read as `faces_at_rest_pointed_at_and_pressed` reads them, with the press then released off the button so nothing is answered. Under a pointer that cannot hover, the first is the face at rest.
  def hovered_and_pressed(button)
    _, hovered, pressed = faces_at_rest_pointed_at_and_pressed(button)
    let_go_elsewhere
    [ hovered, pressed ]
  end

  # Presses one of the reader's own answers with its save held, and returns the held request for `release`.
  def answer_held(verb)
    held = hold("*/registrations/*")
    find(own_answer(verb)).click
    held
  end

  # How far a finger moves the button's face, as the contrast between its face at rest and its face pressed. The press is released off the button, so nothing is answered.
  def press_step(button)
    settle
    at_rest = face(button)
    pressed = face_pressed(button)
    let_go_elsewhere
    face_contrast(at_rest, pressed)
  end

  # Each of the reader's own answers pressed in turn, by name, with its label's and its icon's contrast on the pressed face. The press is released off the button, so nothing is answered.
  def pressed_contrasts
    %w[ Yes Maybe No ].to_h do |verb|
      face_pressed(own_answer(verb))
      readings = [ label_contrast(own_answer(verb)), glyph_contrast(own_answer(verb), ink: "svg") ]
      let_go_elsewhere
      [ verb, readings ]
    end
  end

  def answer(verb, member)
    %([aria-label="#{verb} for #{member.full_name}"])
  end

  def open_roster(sorted_by: nil)
    find("summary", text: "Who’s coming").click
    click_button sorted_by if sorted_by
  end

  # WHY: a helper beside `press_plane_once_answered`, because asking again takes the roster, the plane and its dialog's Send again, three steps every caller repeats.
  def send_again_to(member)
    open_roster
    open_sheet { click_button "Response requested from #{member.full_name}" }
    click_button "Send again"
  end

  # The roster draws no plane on an answered row, so the member answers after the page is drawn and before the press.
  def press_plane_once_answered(event, member)
    visit group_event_path(event.group, event)
    open_roster
    Registration.find_by!(event:, member:).update!(answer: :yes)
    click_button "Request a response from #{member.full_name}"
  end

  # Carla is `rostered_event`'s requested row, so her tinted plane is the one that opens the Send again dialog.
  def open_carlas_request(event)
    visit group_event_path(event.group, event)
    open_roster
    open_sheet { click_button "Response requested from Carla Duke" }
  end

  # WHY: GHI-612 AC1. `record_what_gets_sent` listens in the capture phase, so it sees the trigger's own submit before the dialog controller cancels it; `turbo:submit-start` fires only for a submission Turbo actually sends.
  def record_turbo_submissions
    <<~JAVASCRIPT
      window.submitted = []
      document.addEventListener("turbo:submit-start", event => window.submitted.push(event.target.action))
    JAVASCRIPT
  end

  # Ben is `rostered_event`'s one active member never asked, so the sheet asks one member.
  def open_request_all(event)
    visit group_event_path(event.group, event)
    open_roster
    open_sheet { click_button "Request response for every reserved spot" }
  end

  # WHY: GHI-642. Switching the open sheet's email off and sending it is two steps every request without email repeats; the label is checked before the press, because the button's text holds both labels and would match "Request without email" with the switch still on.
  def request_without_email
    within("dialog[open]") do
      uncheck "Ask them by email"
      expect(page).to have_css ".modal-action .btn-primary", exact_text: "Request without email"
      click_button "Request without email"
    end
  end

  # WHY: granted or denied in the browser context Cuprite opened for this session rather than Chrome's default one, where a setting reaches no page here, as `spec/system/member_detail_spec.rb` sets it.
  def clipboard(permission, setting)
    page.driver.browser.page.command("Browser.setPermission", origin: page.evaluate_script("location.origin"), browserContextId: page.driver.browser.page.context_id, permission: { name: permission }, setting:)
  end

  # WHY: the open sheet's email switch, whether it is on, and whether it paints in the colour the CSS expression resolves to in the same place, so a token compares with a token rather than with a hard-coded value; read once the page has settled, so the switch's colour transition has run.
  def email_switch_colour(expression)
    settled.evaluate_script(<<~JS)
      (() => {
        const toggle = document.querySelector("dialog[open] input[role=switch]")
        const probe = toggle.parentElement.appendChild(document.createElement("span"))
        probe.style.color = #{expression.to_json}
        const same = getComputedStyle(probe).color === getComputedStyle(toggle).color
        probe.remove()
        return [ toggle.checked, same ]
      })()
    JS
  end

  # WHY: the To do alert's copy button and the column it sits in, each wide as rendered, once the alert has drawn the button.
  def copy_button_widths
    expect(page).to have_button "Copy the To do link"
    measure("[ ...document.querySelectorAll('#to_do button.btn-outline') ].map(button => [ button.offsetWidth, button.parentElement.clientWidth ])[0]")
  end

  # The owner and the one other active member of `empty_listed_event`, so the sheet asks two members.
  def open_request_from_all(event)
    visit group_event_path(event.group, event)
    open_roster
    open_sheet { click_button "Request response from all active members" }
  end

  # WHY: #431 AC3. The submit event fires inside the click, so recording it is deterministic where reading the row back would race a request still in flight; a `method="dialog"` form is how the dialog closes, so only another form counts as sending.
  def record_what_gets_sent
    page.execute_script <<~JAVASCRIPT
      window.sent = []
      document.addEventListener("submit", event => { if (event.target.method !== "dialog") window.sent.push(event.target.action) }, true)
    JAVASCRIPT
  end

  # Each sorted-header colour against a probe carrying the class the app uses for it elsewhere, and the gaps you see, name to up arrow and up arrow to down arrow, glyph to glyph and rounded to the pixel.
  def roster_header_reading
    measure(<<~JS)
      (() => {
        const probe = cls => { const s = document.createElement("span"); s.className = cls; document.body.append(s); const c = getComputedStyle(s).color; s.remove(); return c }
        const colour = el => getComputedStyle(el).color
        const glyph = svg => svg.querySelector("path").getBoundingClientRect()
        const [member, status] = document.querySelectorAll("thead th button")
        const [up, down] = member.querySelectorAll("svg")
        const range = document.createRange(); range.selectNodeContents(member.firstChild)
        return {
          running: colour(up) == probe("text-primary"),
          muted: [ down, ...status.querySelectorAll("svg") ].every(a => colour(a) == probe("text-icon-muted")),
          names: [ colour(member) == colour(document.querySelector("tbody td")), colour(status) == probe("text-muted") ],
          gaps: [ Math.round(glyph(up).left - range.getBoundingClientRect().right), Math.round(glyph(down).left - glyph(up).right) ]
        }
      })()
    JS
  end

  def roster_names
    all("tbody tr td:first-child").map(&:text)
  end

  def list_filling_buttons(event)
    [ "form[action='#{group_event_reservation_path(event.group, event)}'] .btn", request_every_reserved_spot(event) ]
  end

  def list_filling_layout(event, buttons = list_filling_buttons(event))
    layout_of("arguments[0].map(selector => document.querySelector(selector))", buttons)
  end

  def empty_list_filling_buttons(event)
    [ "form[action='#{group_event_reservation_path(event.group, event)}'] .btn", request_from_all_active_members(event) ]
  end

  def request_from_all_active_members(event)
    "form[action='#{group_event_list_filling_path(event.group, event)}'] .btn"
  end

  def reserve_every_active_member(event)
    reserve, = list_filling_buttons(event)
    reserve
  end

  def request_every_reserved_spot(event)
    "form[action='#{group_event_response_request_path(event.group, event)}'] .btn"
  end

  # The rendered colour the glyph inherits, read off the button that names it.
  def colour_of(label)
    page.evaluate_script(%(getComputedStyle(document.querySelector("[aria-label^='#{label}'] svg")).color))
  end

  def roster_row(member)
    ActionView::RecordIdentifier.dom_id(member.registrations.sole, :roster)
  end

  # One row lit in each answer's colour, the owner Yes, Ben No and Carla Maybe, and Dan, whose requested response draws the info plane on that row.
  def answered_event
    group = create(:group)
    owner = create(:member, :active, :owner, group:, user: create(:user, :with_full_profile, first_name: "Ana", last_name: "Horvat"))
    ben = create(:member, :active, group:, user: create(:user, :with_full_profile, first_name: "Ben", last_name: "Cole"))
    carla = create(:member, :active, group:, user: create(:user, :with_full_profile, first_name: "Carla", last_name: "Duke"))
    dan = create(:member, :active, group:, user: create(:user, :with_full_profile, first_name: "Dan", last_name: "Fox"))
    event = create(:event, group:, creator: owner, status: :confirmed, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
    create(:registration, event:, member: owner, answer: :yes)
    create(:registration, event:, member: ben, answer: :no)
    create(:registration, event:, member: carla, answer: :maybe)
    create(:registration, event:, member: dan, answer: :unanswered, answer_requested_at: 1.day.ago)

    [ owner, event, ben, carla, dan ]
  end

  # An owner who has answered, Ben, who was never asked, Carla, whose response is requested, and an active
  # member off the list: a row with a lit pill, the plain paper plane on Ben's row, the tinted
  # one on Carla's, Request response for every reserved spot for Ben, and Reserve a spot for every active member for the member off the list. Named, because every row
  # draws a name and the pills and planes are pressed by it.
  def rostered_event
    group = create(:group)
    owner = create(:member, :active, :owner, group:, user: create(:user, :with_full_profile, first_name: "Ana", last_name: "Horvat"))
    ben = create(:member, :active, group:, user: create(:user, :with_full_profile, first_name: "Ben", last_name: "Cole"))
    carla = create(:member, :active, group:, user: create(:user, :with_full_profile, first_name: "Carla", last_name: "Duke"))
    create(:member, :active, group:)
    event = create(:event, group:, creator: owner, status: :confirmed, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
    create(:registration, event:, member: owner, answer: :yes)
    create(:registration, event:, member: ben, answer: :unanswered)
    create(:registration, event:, member: carla, answer: :unanswered, answer_requested_at: Time.current)

    [ owner, event, ben ]
  end

  # An open event whose roster holds one member under the given name, unanswered, read by the group's owner.
  def long_named_roster(first_name:, last_name:)
    owner = create(:member, :active, :owner)
    long = create(:member, :active, group: owner.group, user: create(:user, first_name:, last_name:))
    event = create(:event, group: owner.group, creator: owner, status: :confirmed, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)
    create(:registration, event:, member: long, answer: :unanswered)

    [ owner, event, long ]
  end

  # An open event nobody is on yet, in a group of two active members.
  def empty_listed_event
    group = create(:group)
    owner = create(:member, :active, :owner, group:, user: create(:user, :with_full_profile, first_name: "Ana", last_name: "Horvat"))
    create(:member, :active, group:)
    event = create(:event, group:, creator: owner, status: :confirmed, starts_at: 2.days.from_now, ends_at: 2.days.from_now + 2.hours)

    [ owner, event ]
  end
end
