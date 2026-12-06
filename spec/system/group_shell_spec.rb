require "rails_helper"

# Only what a browser adds. Which controls a given reader sees - the pencil for an owner, the
# switcher for a reader with two groups, nothing at all for a signed-out visitor - is
# `spec/requests/groups_spec.rb`'s assertion, and per the duplication rule in `.agents/testing.md`
# it does not come back here.
#
# What no request spec can reach is whether the chrome paints, whether the two tab placements swap
# at the breakpoint, whether tapping a tab lands anywhere, whether the switcher opens and closes,
# and whether an icon-only control has a name. Those are what this file is for.
#
# The paint targets are the group mark and the avatar rather than the header or the dock. Both of
# those carry `bg-base-100`, which in light is `oklch(100% 0 0)` - the same colour as the surface
# behind them - so a correctly painted header scores 1.0 and reads as painting nothing, exactly as
# `body` does. The mark is a `status status-primary` over that surface and the avatar is
# `bg-base-300` over it, so both are things the matcher can actually judge; the text on the dock is
# measured against its own surface by `be_accessible`, which is the layer that reads text contrast.
RSpec.describe "The group shell", type: :system do
  it "paints the group mark and the avatar in light, with no accessibility violations" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    sign_in_as member.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)

    expect(rendered_colour_scheme).to eq "light"
    expect(page).to paint "header .status"
    expect(page).to paint ".avatar > div"
    expect(page).to be_accessible
  end

  it "paints the group mark and the avatar in dark, with no accessibility violations" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    sign_in_as member.user
    prefer_colour_scheme :dark
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)

    expect(rendered_colour_scheme).to eq "dark"
    expect(page).to paint "header .status"
    expect(page).to paint ".avatar > div"
    expect(page).to be_accessible
  end

  # Nothing below the browser can see which placement paints: both sets are in the markup at every
  # width, so a request spec finds two of each tab whatever the viewport.
  it "shows the tabs as the dock below the breakpoint" do
    member = create(:member, group: create(:group))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)

    expect(page).to have_css ".dock a[aria-label='Events']", visible: :visible
    expect(page).to have_css ".navbar a[aria-label='Events']", visible: :hidden
  end

  it "draws the dock's icons at 24px" do
    member = create(:member, group: create(:group))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)

    expect(width_of(".dock a[aria-label='Events'] svg")).to eq 24
  end

  it "draws the header's tab icons at 24px" do
    member = create(:member, group: create(:group))
    sign_in_as member.user
    resize_to ViewportHelper::DESKTOP

    visit group_path(member.group)

    expect(width_of(".navbar a[aria-label='Events'] svg")).to eq 24
  end

  it "moves the tabs into the header above the breakpoint" do
    member = create(:member, group: create(:group))
    sign_in_as member.user
    resize_to ViewportHelper::DESKTOP

    visit group_path(member.group)

    expect(page).to have_css ".navbar a[aria-label='Events']", visible: :visible
    expect(page).to have_css ".dock a[aria-label='Events']", visible: :hidden
  end

  # A desktop scrollbar takes its width only from a page long enough to scroll, which moved the centred column between a short screen and a long one. The gutter is the fix, read off a short screen, where daisyUI's own rule leaves it `auto`. Its effect cannot be measured here: Ferrum launches Chromium with `--hide-scrollbars`, so no page in this suite has a scrollbar to take width.
  it "keeps the scrollbar's gutter on a screen too short to scroll" do
    member = create(:member, group: create(:group))
    sign_in_as member.user
    resize_to ViewportHelper::DESKTOP

    visit group_members_path(member.group)

    expect(page.evaluate_script("getComputedStyle(document.documentElement).scrollbarGutter")).to eq "stable"
  end

  # A Turbo navigation, which is the one thing a request spec cannot assert: that the tab is a
  # control a person can use and that it arrives where it says.
  it "lands on the events list when the Events tab is used" do
    member = create(:member, group: create(:group))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)
    within(".dock") { click_link "Events" }

    expect(page).to have_current_path group_events_path(member.group)
  end

  it "lands on the members list when the Members tab is used" do
    member = create(:member, group: create(:group))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)
    within(".dock") { click_link "Members" }

    expect(page).to have_current_path group_members_path(member.group)
  end

  # Asserted on the rendered page rather than on the helper: the helper spec proves the mapping,
  # this proves the mapping reaches the markup.
  it "keeps the Events tab marked once inside that section" do
    member = create(:member, group: create(:group))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_events_path(member.group)

    expect(page).to have_css ".dock a[aria-label='Events'][aria-current='page']"
  end

  it "keeps the tab of the page the feedback was sent from marked on the thank-you page" do
    member = create(:member, group: create(:group))
    feedback = create(:feedback, user: member.user, page: "/groups/#{member.group.id}/members")
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit feedback_path(feedback)

    expect(page).to have_css ".dock a[aria-label='Members'][aria-current='page']"
  end

  it "opens the switcher and leads to the reader's other group" do
    member = create(:member, group: create(:group, name: "Riverside Choir"))
    other = create(:member, user: member.user, group: create(:group, name: "Harbour Band"))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)
    find("#group-switcher summary").click
    within("#group-switcher") { click_link "Harbour Band" }

    expect(page).to have_current_path group_path(other.group)
  end

  # Whether the name fits is geometry, which nothing below the browser can measure: the markup is
  # the same string at every width, so a request spec sees a full name however little room it has.
  # Watched failing against `navbar-end`, which reserves half the row: 225px of box for 265px of
  # name.
  it "leaves the group's name the room the trailing controls are not using" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Community Choir"))
    create(:member, user: member.user, group: create(:group, name: "Harbour Band"))
    sign_in_as member.user
    resize_to ViewportHelper::DESKTOP

    visit group_path(member.group)

    expect(page).to have_text "Riverside Community Choir"
    expect(truncated?(".navbar h1")).to be false
  end

  # The two chevrons swap on the details' own `[open]`, through `group-open:`, so the flip is CSS that only a browser resolves.
  it "points the switcher's chevron up while the menu is open, and down again once closed" do
    member = create(:member, group: create(:group, name: "Riverside Choir"))
    create(:member, user: member.user, group: create(:group, name: "Harbour Band"))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE
    shown = "[ ...document.querySelectorAll('#group-switcher summary svg') ].map(icon => getComputedStyle(icon).display != 'none')"

    visit group_path(member.group)
    closed = page.evaluate_script(shown)
    find("#group-switcher summary").click

    expect([ closed, page.evaluate_script(shown) ]).to eq [ [ true, false ], [ false, true ] ]
  end

  # WHY: GHI-558 AC3. Nothing hovers under this driver, as on a phone, so the pointer still resting on the chevron once the menu opens must leave it untinted.
  it "tints the switcher's chevron under a finger, and lets the tint go once it lifts" do
    member = create(:member, group: create(:group, name: "Riverside Choir"))
    create(:member, user: member.user, group: create(:group, name: "Harbour Band"))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)
    pressed = face_pressed("#group-switcher summary .btn")
    lift

    expect(page).to have_css "#group-switcher[open]"
    expect(face("#group-switcher summary .btn")).not_to eq pressed
    expect(page).not_to paint "#group-switcher summary .btn"
  end

  # WHY: GHI-558. A tap on a link opens the next page before a 0.2s fade could show, so the tint lands whole the moment the press does and only the release fades.
  it "tints a pressed icon button at once, and fades the tint only on release" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE
    running = "document.querySelector(\"header [aria-label='Edit group']\").getAnimations().length"

    visit group_path(member.group)
    hold_down "header [aria-label='Edit group']"
    pressed = page.evaluate_script(running)
    let_go_elsewhere

    expect([ pressed, page.evaluate_script(running) ]).to match [ 0, be_positive ]
  end

  # The rows are ghost links whose hover and active fills would touch edge to edge, so they keep 8px between them, the app's gap between separate controls.
  it "keeps 8px between the switcher's rows" do
    member = create(:member, group: create(:group))
    create(:member, user: member.user, group: create(:group))
    sign_in_as member.user

    visit group_path(member.group)
    find("#group-switcher summary").click

    expect(page.evaluate_script("(rows => Math.round(rows[1].getBoundingClientRect().top - rows[0].getBoundingClientRect().bottom))([ ...document.querySelectorAll('#group-switcher li a') ])")).to eq 8
  end

  # A `<details>` closes from its own summary alone, so the dropdown controller is what closes the menu on a click elsewhere.
  it "closes the switcher's menu on a click elsewhere" do
    member = create(:member, group: create(:group))
    create(:member, user: member.user, group: create(:group))
    sign_in_as member.user

    visit group_path(member.group)
    find("#group-switcher summary").click
    find("main").click

    expect(page.evaluate_script("document.getElementById('group-switcher').open")).to be false
  end

  # And on Escape, handing focus back to the summary so the keyboard is where it was.
  it "closes the switcher's menu on Escape, focus back on its summary" do
    member = create(:member, group: create(:group))
    create(:member, user: member.user, group: create(:group))
    sign_in_as member.user

    visit group_path(member.group)
    find("#group-switcher summary").click
    page.driver.browser.keyboard.type(:Escape)

    expect(page.evaluate_script("[ document.getElementById('group-switcher').open, document.activeElement.tagName ]")).to eq [ false, "SUMMARY" ]
  end

  # The header's flex slack has been wrong twice: once reserving half the row, once stretching the
  # name's box past its text so the controls sat at the far end of it. Neither is visible to
  # `truncated?`, whose `scrollWidth > clientWidth` is false either way, so this measures the gap
  # between the name and the chevron's circle instead, 4px.
  #
  # Watched failing against the pre-fix markup - `grow` on the name and no spacer - which answered
  # 79px to the chevron's glyph at this width.
  # WHY: GHI-585 AC2. The chevron's circle sits as close to the name as the back chevron's does to a pushed screen's title.
  it "keeps the name's controls beside it and the avatar at the row's end" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    create(:member, user: member.user, group: create(:group, name: "Harbour Band"))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)

    expect(gap_after_text("header h1", "#group-switcher summary .btn")).to eq 4
    expect(gap_to_row_end("#me-menu summary", "header")).to eq 0
  end

  # WHY: #368; the header is fixed-height chrome, so a long name trims there and its controls stay on the screen; the `title` the trim carries is `spec/helpers/trim_helper_spec.rb`'s.
  # WHY: GHI-585 AC4. A trimmed name keeps the chevron's circle 4px after it and the pencil's 8px after that.
  it "trims a long one-word group name in the header, its controls kept on a phone" do
    member = create(:member, :owner, group: create(:group, name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious"))
    create(:member, user: member.user, group: create(:group, name: "Harbour Band"))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)

    expect(truncated?("header h1")).to be true
    expect(horizontal_overflow).to eq 0
    expect(gap_to_row_end("#me-menu summary", "header")).to eq 0
    expect([ gap_between("header h1", "#group-switcher summary .btn"), gap_between("#group-switcher summary .btn", "header [aria-label='Edit group']") ]).to eq [ 4, 8 ]
  end

  # WHY: GHI-585 AC4. With one group the pencil's circle follows a trimmed name 4px after it, as it does a whole one.
  it "keeps the pencil's circle 4px after a trimmed group name with one group" do
    member = create(:member, :owner, group: create(:group, name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious"))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)

    expect(truncated?("header h1")).to be true
    expect(gap_between("header h1", "header [aria-label='Edit group']")).to eq 4
  end

  # WHY: GHI-585 AC4, as the one-word name above.
  it "trims a long multi-word group name in the header, its controls kept on a phone" do
    member = create(:member, :owner, group: create(:group, name: "The Extraordinarily Long Named Riverside Community Choir Of Greater Springfield"))
    create(:member, user: member.user, group: create(:group, name: "Harbour Band"))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)

    expect(truncated?("header h1")).to be true
    expect(horizontal_overflow).to eq 0
    expect(gap_to_row_end("#me-menu summary", "header")).to eq 0
    expect([ gap_between("header h1", "#group-switcher summary .btn"), gap_between("#group-switcher summary .btn", "header [aria-label='Edit group']") ]).to eq [ 4, 8 ]
  end

  # WHY: #368; the open switcher is where a name the header trims is read whole, so its row wraps the name and keeps the owner badge inside the menu.
  it "wraps a long one-word group name whole in the open switcher on a phone" do
    member = create(:member, :owner, group: create(:group, name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious"))
    create(:member, user: member.user, group: create(:group, name: "Harbour Band"))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)
    find("#group-switcher summary").click

    expect(truncated?("#group-switcher a[aria-current='true'] span.font-heading")).to be false
    expect(gap_to_row_end("#group-switcher a[aria-current='true'] .badge", "#group-switcher ul")).to be >= 0
    expect(horizontal_overflow).to eq 0
  end

  it "wraps a long multi-word group name whole in the open switcher on a phone" do
    member = create(:member, :owner, group: create(:group, name: "The Extraordinarily Long Named Riverside Community Choir Of Greater Springfield"))
    create(:member, user: member.user, group: create(:group, name: "Harbour Band"))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)
    find("#group-switcher summary").click

    expect(truncated?("#group-switcher a[aria-current='true'] span.font-heading")).to be false
    expect(gap_to_row_end("#group-switcher a[aria-current='true'] .badge", "#group-switcher ul")).to be >= 0
    expect(horizontal_overflow).to eq 0
  end

  # WHY: GHI-585 AC3. The chevron and the pencil are two icon buttons side by side, so their circles stand `controls` apart as any two do.
  it "draws the header's chevron and pencil at 20px, their circles 8px apart" do
    member = create(:member, :owner, group: create(:group))
    create(:member, user: member.user, group: create(:group))
    sign_in_as member.user

    visit group_path(member.group)

    expect([ width_of("#group-switcher summary svg"), width_of("header [aria-label='Edit group'] svg"), gap_between("#group-switcher summary .btn", "header [aria-label='Edit group']") ]).to eq [ 20, 20, 8 ]
  end

  # WHY: GHI-585 AC1. Without a switcher the pencil's circle takes the chevron's place, 4px after the name.
  it "sets the header's pencil's circle 4px from the name when there is no switcher" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    sign_in_as member.user

    visit group_path(member.group)

    expect(gap_after_text("header h1", "header [aria-label='Edit group']")).to eq 4
  end

  it "paints a pushed screen, whose back chevron leads up to the section" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    sign_in_as member.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit edit_group_path(member.group)
    expect(page).to paint ".avatar > div"
    expect(page).to be_accessible

    click_link "Back"

    expect(page).to have_current_path group_path(member.group)
  end

  # WCAG 2.2's 2.5.8 asks for a 24px target; the chevron's box is the 32px every icon control has, and the chevron stays where the title expects it.
  it "gives the back chevron a 32px target without moving it" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit edit_group_path(member.group)

    expect(page.evaluate_script(<<~JS)).to eq [ 32, 32, 20, 10 ]
      ((link, chevron, title) => [ link.width, link.height, chevron.width, Math.round(title.left - chevron.right) ])(...[ "header a[aria-label='Back']", "header a[aria-label='Back'] svg", "header h1" ].map(selector => document.querySelector(selector).getBoundingClientRect()))
    JS
  end

  # WHY: GHI-558. The back chevron is an icon control like the pencil beside a group's name, so a finger on it tints it as one, edge to edge with no rim.
  it "tints the back chevron under a finger, as every icon button" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit edit_group_path(member.group)
    at_rest = face("header a[aria-label='Back']")
    pressed = face_pressed("header a[aria-label='Back']")
    ringed = rim("header a[aria-label='Back']")
    let_go_elsewhere

    expect(pressed).not_to eq at_rest
    expect(ringed).to eq pressed
  end

  # `text-primary` is the colour the current tab, the back chevron and the icon buttons all paint,
  # so primary against `base-100` is the theme's one text-on-ground pair the shell depends on. axe
  # cannot see it: the tab is an icon with no text. Watched failing at 3.0:1 with light primary set
  # to the brand's #c67139, which daisyUI's stock light passes, and at 3.4:1 against stock dark.
  it "paints the current tab in primary at AA contrast in light" do
    member = create(:member, group: create(:group))
    sign_in_as member.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)

    expect(rendered_colour_scheme).to eq "light"
    expect(text_contrast(".dock a[aria-current='page']")).to be >= ContrastHelper::WCAG_AA
  end

  it "paints the current tab in primary at AA contrast in dark" do
    member = create(:member, group: create(:group))
    sign_in_as member.user
    prefer_colour_scheme :dark
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)

    expect(rendered_colour_scheme).to eq "dark"
    expect(text_contrast(".dock a[aria-current='page']")).to be >= ContrastHelper::WCAG_AA
  end

  # The Tab goes to the page through Ferrum's keyboard rather than `send_keys`, which clicks its
  # element first: on `body` that starts the order from the dock, and on the switcher it opens the
  # menu. The style matcher retries, which is what waits out daisyUI's `border-color` transition:
  # read at once, the border is still on its way from the ghost button's transparent one. Watched
  # failing with the focus rule removed, where daisyUI's own 2px outline ring paints over a 1px
  # border. The inset line in the ground colour is what shows on a primary fill, where a primary
  # border cannot; on this ghost button it is invisible but computed all the same, and was watched
  # failing before its rule existed.
  it "thickens a focused button's border in primary rather than drawing a ring" do
    member = create(:member, :owner, group: create(:group))
    create(:member, user: member.user, group: create(:group))
    sign_in_as member.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit group_path(member.group)
    page.driver.browser.keyboard.type(:Tab, :Tab)

    expect(page).to have_css "[aria-label='Edit group']:focus-visible",
      style: { "outline-style" => "none", "border-top-width" => "2px", "border-top-color" => "rgb(140, 73, 26)",
               "box-shadow" => "rgb(245, 234, 216) 0px 0px 0px 2px inset" }
  end

  # The switcher's summary is a name and a chevron rather than a button, so it shows focus as an outline in primary around both.
  it "outlines the focused switcher in primary" do
    member = create(:member, group: create(:group))
    create(:member, user: member.user, group: create(:group))
    sign_in_as member.user
    prefer_colour_scheme :light

    visit group_path(member.group)
    page.driver.browser.keyboard.type(:Tab)

    expect(page).to have_css "#group-switcher summary:focus-visible", style: { "outline-style" => "solid", "outline-color" => "rgb(140, 73, 26)" }
  end

  # `document.fonts.load` rather than `document.fonts.check`, which answers true for a family no
  # `@font-face` declares, so it passes with the fonts gone. `load` resolves to the faces it
  # fetched: none without the rules, a rejection on a URL Propshaft did not digest, and the latin
  # face of each family here. Watched failing with the `@font-face` rules removed.
  it "loads Alegreya and Commissioner from the asset pipeline" do
    member = create(:member, group: create(:group))
    sign_in_as member.user

    visit group_path(member.group)

    expect(page.evaluate_async_script(<<~JAVASCRIPT)).to eq [ 1, 1 ]
      const done = arguments[arguments.length - 1];
      Promise.all([ document.fonts.load("600 16px Alegreya"), document.fonts.load("16px Commissioner") ])
        .then((faces) => done(faces.map((face) => face.length)), (error) => done(String(error)));
    JAVASCRIPT
  end

  it "draws Croatian and Serbian Cyrillic letters in both faces without falling back" do
    member = create(:member, group: create(:group))
    sign_in_as member.user

    visit group_path(member.group)

    expect(font_fallbacks([ "600 25px Alegreya", "16px Commissioner" ], "ČĆĐŠŽčćđšžЂЈЉЊЋЏђјљњћџ")).to eq []
  end
end
