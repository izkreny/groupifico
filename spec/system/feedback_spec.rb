require "rails_helper"

# Only what a browser adds: the screens painting, the draft kept across a visit, the picked screenshots drawn as thumbnails, and the device details only JavaScript can read. What the form draws and what a submission saves without them is `spec/requests/feedbacks_spec.rb`'s.
RSpec.describe "Sending feedback", type: :system do
  # "Cancel | Send" fits the 268px row a 300px window leaves, narrower than the 288px a wider two-button row needs: half of it each, less the 8px gap.
  it "shares one line equally between its two buttons in a 300px window" do
    sign_in_as create(:user)
    resize_to [ 300, 700 ]

    visit new_feedback_path

    expect(page).to have_button "Send"
    expect(form_actions_layout).to eq({ "buttons" => [ [ "Cancel", 130 ], [ "Send", 130 ] ], "lines" => 1 })
  end

  it "paints the form in light, with no accessibility violations" do
    sign_in_as create(:user)
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit new_feedback_path

    expect(rendered_colour_scheme).to eq "light"
    expect(page).to paint "form .btn-primary"
    expect(page).to be_accessible
  end

  it "paints the form in dark, with no accessibility violations" do
    sign_in_as create(:user)
    prefer_colour_scheme :dark
    resize_to ViewportHelper::MOBILE

    visit new_feedback_path

    expect(rendered_colour_scheme).to eq "dark"
    expect(page).to paint "form .btn-primary"
    expect(page).to be_accessible
  end

  # WHY: #721 AC2, here and in the dark example below; the words' colour is what tells the kinds apart, since a soft alert of no kind still tints its background.
  it "sets the hint atop the form in the light theme's info colour" do
    sign_in_as create(:user)
    prefer_colour_scheme :light

    visit new_feedback_path

    expect(rendered_colour_scheme).to eq "light"
    expect(find(".alert", text: "Something looks wrong?").evaluate_script("getComputedStyle(this).color")).to eq "rgb(24, 90, 137)"
  end

  it "sets the hint atop the form in the dark theme's info colour" do
    sign_in_as create(:user)
    prefer_colour_scheme :dark

    visit new_feedback_path

    expect(rendered_colour_scheme).to eq "dark"
    expect(find(".alert", text: "Something looks wrong?").evaluate_script("getComputedStyle(this).color")).to eq "rgb(121, 177, 224)"
  end

  it "keeps a typed description when the member leaves the form and comes back" do
    sign_in_as create(:user)

    visit new_feedback_path
    fill_in "Please describe the issue in as much detail as possible.", with: "The dock covers Save."
    visit root_path
    visit new_feedback_path

    expect(page).to have_field "Please describe the issue in as much detail as possible.", with: "The dock covers Save."
  end

  it "refuses a screenshot over 5 MB as it is picked, keeping the ones already picked" do
    sign_in_as create(:user)

    visit new_feedback_path
    pick_screenshot_made_in_page
    pick_file_made_in_page "big.png", type: "image/png", bytes: 5.megabytes + 1

    expect(page).to have_text "big.png is larger than 5 MB, the most a screenshot can be."
    expect(page).to have_button "Remove screenshot 1"
    expect(page).to have_no_button "Remove screenshot 2"
    expect(page).to be_accessible
  end

  it "refuses a HEIC photo as it is picked, with the hint to take a screenshot" do
    sign_in_as create(:user)

    visit new_feedback_path
    pick_file_made_in_page "photo.heic", type: "image/heic", bytes: 100

    expect(page).to have_text "photo.heic is a HEIC photo, which can't be sent. Take a screenshot instead."
    expect(page).to have_no_button "Remove screenshot 1"
  end

  it "draws each picked screenshot and hides the tile once three are picked" do
    sign_in_as create(:user)

    visit new_feedback_path
    attach_file "feedback[screenshots][]", file_fixture("screenshot-1.png").to_s
    attach_file "feedback[screenshots][]", file_fixture("screenshot-2.png").to_s
    attach_file "feedback[screenshots][]", file_fixture("screenshot-3.png").to_s

    expect(page).to have_button "Remove screenshot 3"
    expect(page).to have_no_text "Add screenshot"

    click_button "Remove screenshot 2"

    expect(page).to have_text "Add screenshot"
  end

  # WHY: GHI-565 AC2. The circle draws 24px, so a press 21px from its centre lands on the button only through the invisible square around it, which is what makes the target 44px.
  it "takes a press at each corner of a 44px square around a screenshot's remove button on a phone" do
    sign_in_as create(:user)
    resize_to ViewportHelper::MOBILE

    visit new_feedback_path
    pick_screenshot_made_in_page

    expect(settled.find_button("Remove screenshot 1").evaluate_script(<<~JS)).to eq [ "Remove screenshot 1" ] * 4
      (box => [ [ -21, -21 ], [ 21, -21 ], [ -21, 21 ], [ 21, 21 ] ].map(([ dx, dy ]) => document.elementFromPoint(box.left + box.width / 2 + dx, box.top + box.height / 2 + dy)?.closest("button")?.getAttribute("aria-label")))(this.getBoundingClientRect())
    JS
  end

  # WHY: GHI-565 AC2. A press 4px below and left of the button's box falls 23px from the circle's centre, outside its 12px radius, so it removes the screenshot only through the square. Pressed by its coordinates, because a click on the button would land on its centre.
  it "removes a screenshot pressed just outside its remove button's circle on a phone" do
    sign_in_as create(:user)
    resize_to ViewportHelper::MOBILE

    visit new_feedback_path
    pick_screenshot_made_in_page
    x, y = settled.find_button("Remove screenshot 1").evaluate_script("(box => [ box.left - 4, box.bottom + 4 ])(this.getBoundingClientRect())")
    page.driver.browser.mouse.click(x:, y:)

    expect(page).to have_no_button "Remove screenshot 1"
  end

  # WHY: GHI-565 AC1 and AC5. The square covers only the picture's top-right corner, so a press on its middle keeps it.
  it "keeps a screenshot pressed in the middle of its thumbnail on a phone" do
    sign_in_as create(:user)
    resize_to ViewportHelper::MOBILE

    visit new_feedback_path
    pick_screenshot_made_in_page
    x, y = settled.find("[data-screenshots-target~=thumbnail]").evaluate_script("(box => [ box.left + box.width / 2, box.top + box.height / 2 ])(this.getBoundingClientRect())")
    page.driver.browser.mouse.click(x:, y:)

    expect(page).to have_button "Remove screenshot 1"
  end

  # WHY: GHI-565 AC4. Two picked screenshots and the Add screenshot tile, measured as drawn, since the size and the gap are the point.
  it "draws each screenshot and the add tile 90px square, 20px apart, on a phone" do
    sign_in_as create(:user)
    resize_to ViewportHelper::MOBILE

    visit new_feedback_path
    pick_screenshot_made_in_page
    pick_screenshot_made_in_page

    expect(page).to have_button "Remove screenshot 2"
    expect(settled.find("[role=group][aria-label=Screenshots]").evaluate_script(<<~JS)).to eq({ "sizes" => [ [ 90, 90 ] ] * 3, "gaps" => [ 20, 20 ] })
      (tiles => ({ sizes: tiles.map(box => [ box.width, box.height ]), gaps: tiles.slice(1).map((box, index) => box.left - tiles[index].right) }))([ ...this.querySelectorAll("[data-screenshots-target~=thumbnail], [data-screenshots-target=add]") ].map(tile => tile.getBoundingClientRect()))
    JS
  end

  # WHY: GHI-565 AC5. The circle's size and where its centre sits against the thumbnail's top-right corner, measured as drawn.
  it "draws a screenshot's remove button as a 24px circle centred 4px in from its top-right corner on a phone" do
    sign_in_as create(:user)
    resize_to ViewportHelper::MOBILE

    visit new_feedback_path
    pick_screenshot_made_in_page

    expect(settled.find_button("Remove screenshot 1").evaluate_script(<<~JS)).to eq [ 24, 24, 4, 4 ]
      ((button, tile) => [ button.width, button.height, tile.right - (button.left + button.width / 2), button.top + button.height / 2 - tile.top ])(this.getBoundingClientRect(), this.closest("[data-screenshots-target~=thumbnail]").getBoundingClientRect())
    JS
  end

  # WHY: GHI-565 AC5. In a 320px window three 90px tiles and their gaps no longer fit one row, so the third wraps below the first; a press near the first picture's bottom-right is where the third's square would reach if the rows sat closer than its 18px. Pressed by its coordinates, because the press is meant for the picture.
  it "keeps every screenshot when the first is pressed near its bottom-right above a wrapped row in a 320px window" do
    sign_in_as create(:user)
    resize_to [ 320, 700 ]

    visit new_feedback_path
    3.times { pick_screenshot_made_in_page }
    expect(page).to have_button "Remove screenshot 3"
    x, y = settled.first("[data-screenshots-target~=thumbnail]").evaluate_script("(box => [ box.right - 10, box.bottom - 4 ])(this.getBoundingClientRect())")
    page.driver.browser.mouse.click(x:, y:)

    expect(page).to have_button "Remove screenshot 3"
  end

  # WHY: GHI-565 AC6. The ✕ sits half over the page, so its face has to stand apart from the page, and its glyph from its face, by WCAG's 3:1 for a control's parts.
  it "draws a screenshot's remove button apart from the page with a legible ✕ in light" do
    sign_in_as create(:user)
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit new_feedback_path
    pick_screenshot_made_in_page
    button = "[data-screenshots-target~=thumbnail] button"

    expect(rendered_colour_scheme).to eq "light"
    expect(face_contrast(face(button), face("body"))).to be >= ContrastHelper::WCAG_NON_TEXT
    expect(glyph_contrast(button)).to be >= ContrastHelper::WCAG_NON_TEXT
  end

  # WHY: GHI-565 AC6. The ✕ sits half over the page, so its face has to stand apart from the page, and its glyph from its face, by WCAG's 3:1 for a control's parts.
  it "draws a screenshot's remove button apart from the page with a legible ✕ in dark" do
    sign_in_as create(:user)
    prefer_colour_scheme :dark
    resize_to ViewportHelper::MOBILE

    visit new_feedback_path
    pick_screenshot_made_in_page
    button = "[data-screenshots-target~=thumbnail] button"

    expect(rendered_colour_scheme).to eq "dark"
    expect(face_contrast(face(button), face("body"))).to be >= ContrastHelper::WCAG_NON_TEXT
    expect(glyph_contrast(button)).to be >= ContrastHelper::WCAG_NON_TEXT
  end

  it "draws no picked screenshot when the member comes back to the form" do
    sign_in_as create(:user)

    visit new_feedback_path
    pick_screenshot_made_in_page
    click_link "Cancel"
    expect(page).to have_no_field "Please describe the issue in as much detail as possible."
    page.go_back

    expect(page).to have_text "Add screenshot"
    expect(page).to have_no_button "Remove screenshot 1"
  end

  it "sends a screenshot and the device details, then thanks the member" do
    user = create(:user)
    sign_in_as user
    resize_to ViewportHelper::MOBILE

    visit new_feedback_path
    pick_screenshot_made_in_page
    fill_in "Please describe the issue in as much detail as possible.", with: "The dock covers Save."
    click_button "Send"

    expect(page).to have_text "Thank you"
    expect([ user.feedbacks.sole.screenshots.count, user.feedbacks.sole.viewport_width ]).to eq [ 1, "390" ]
  end

  it "forgets the draft once the feedback is sent" do
    sign_in_as create(:user)

    visit new_feedback_path
    fill_in "Please describe the issue in as much detail as possible.", with: "The dock covers Save."
    click_button "Send"
    expect(page).to have_text "Thank you"
    visit new_feedback_path

    expect(page).to have_field "Please describe the issue in as much detail as possible.", with: ""
  end

  it "paints the thank-you page, with no accessibility violations" do
    feedback = create(:feedback)
    sign_in_as feedback.user
    resize_to ViewportHelper::MOBILE

    visit feedback_path(feedback)

    expect(page).to paint "main .btn-primary"
    expect(page).to be_accessible
  end

  # WHY: only the declared type and the size matter to the check at pick time, so the file is made in the page rather than attached through CDP, for the reason `pick_screenshot_made_in_page` gives.
  def pick_file_made_in_page(name, type:, bytes:)
    page.execute_script(<<~JS, name, type, bytes)
      const [ name, type, bytes ] = arguments
      const input = document.querySelector("input[type=file]")
      const transfer = new DataTransfer()
      transfer.items.add(new File([ new Uint8Array(bytes) ], name, { type }))
      input.files = transfer.files
      input.dispatchEvent(new Event("input", { bubbles: true }))
    JS
  end

  # WHY: a file CDP attaches cannot be read back in headless Chromium, so its thumbnail draws broken and submitting or leaving the page stalls the browser; a file the page makes itself goes through the same input as a phone's pick.
  def pick_screenshot_made_in_page
    page.evaluate_async_script(<<~JS)
      const done = arguments[0]
      const canvas = document.createElement("canvas")
      canvas.width = 120
      canvas.height = 200
      canvas.toBlob(blob => {
        const input = document.querySelector("input[type=file]")
        const transfer = new DataTransfer()
        transfer.items.add(new File([ blob ], "made-in-page.png", { type: "image/png" }))
        input.files = transfer.files
        input.dispatchEvent(new Event("input", { bubbles: true }))
        done()
      }, "image/png")
    JS
    expect(page).to have_button "Remove screenshot 1"
  end
end
