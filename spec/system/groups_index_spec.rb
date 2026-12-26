require "rails_helper"

# Only what a browser adds. Which groups the index lists, and for whom, is `spec/requests/
# groups_spec.rb`'s assertion and per the duplication rule in `.agents/testing.md` it does not come
# back here. What no request spec can reach is whether either theme reaches the page at all: the
# markup is identical under both, and the whole difference lives in the compiled stylesheet.
#
# Each example states its own preference rather than one of them relying on the driver reset, so
# the pair passes under either order, as `config.order = :random` requires. Both also state a
# width, for the same reason: an example that names none answers for whichever side of the shell's
# breakpoint the driver's own window happens to be on.
#
# WHY: every member here holds a second current group, since a member of exactly one is taken straight to it rather than shown this screen (#498).
RSpec.describe "The groups index", type: :system do
  it "paints in light when the device prefers light" do
    # WHY: a group of two, because a group of one draws no muted brackets for axe to measure.
    member = create(:member, group: create(:member).group)
    create(:member, user: member.user)
    sign_in_as member.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit groups_path

    expect(rendered_colour_scheme).to eq "light"
    expect(page).to paint ".btn-primary"
    # The avatar is what the paint matcher can judge on this screen: `bg-base-300` over the page's
    # own surface, where the header itself carries `bg-base-100` and would composite to 1.0.
    expect(page).to paint ".avatar > div"
    expect(page).to be_accessible
  end

  # `.btn-primary` for the same reason `spec/system/paint_matcher_spec.rb` picks it: Tailwind
  # compiles only the classes it finds, and the index's own "New group" link carries these, so they
  # are certain to be in the build. `body` would not do - light `base-100` is `oklch(100% 0 0)`,
  # identical to the surface the matcher composites against, so a correctly painted page scores 1.0
  # and reads as painting nothing.
  it "paints in dark when the device prefers dark" do
    # WHY: a group of two, because a group of one draws no muted brackets for axe to measure.
    member = create(:member, group: create(:member).group)
    create(:member, user: member.user)
    sign_in_as member.user
    prefer_colour_scheme :dark
    resize_to ViewportHelper::MOBILE

    visit groups_path

    expect(rendered_colour_scheme).to eq "dark"
    expect(page).to paint ".btn-primary"
    expect(page).to be_accessible
  end

  # The card is `bg-base-200` over the page's own `base-100`, so it is a surface the matcher can
  # judge, and the tag sits on the card. Neither is in the two examples above, whose subject is the
  # theme reaching the page at all rather than this screen's own furniture.
  it "paints a card and the tag on it" do
    member = create(:member, :owner, group: create(:group, name: "Riverside Choir"))
    create(:member, user: member.user)
    sign_in_as member.user
    prefer_colour_scheme :light
    resize_to ViewportHelper::MOBILE

    visit groups_path

    expect(page).to paint ".card"
    expect(page).to paint ".badge"
  end

  # WHY: #368; a card wraps a long name and keeps its owner badge inside the card.
  it "wraps a long one-word group name inside its card on a phone" do
    member = create(:member, :owner, group: create(:group, name: "Simpsoncalifragilisticexpialaciousannoyedgruntcious"))
    create(:member, user: member.user)
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit groups_path

    expect(page).to have_css ".badge", text: "owner"
    expect(gap_to_row_end("#group_#{member.group.id} .badge", "#group_#{member.group.id} .card-body")).to be >= 0
    expect(horizontal_overflow).to eq 0
  end

  it "wraps a long multi-word group name inside its card on a phone" do
    member = create(:member, :owner, group: create(:group, name: "The Extraordinarily Long Named Riverside Community Choir Of Greater Springfield"))
    create(:member, user: member.user)
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit groups_path

    expect(page).to have_css ".badge", text: "owner"
    expect(gap_to_row_end("#group_#{member.group.id} .badge", "#group_#{member.group.id} .card-body")).to be >= 0
    expect(horizontal_overflow).to eq 0
  end

  # A Turbo navigation. The whole card is the link, so this also proves the tap target is the card
  # rather than something inside it: a click at the meta line's text has to land on the group.
  it "lands on the group when its card is used" do
    member = create(:member, group: create(:group, name: "Riverside Choir"))
    create(:member, user: member.user)
    sign_in_as member.user
    resize_to ViewportHelper::MOBILE

    visit groups_path
    click_link "Riverside Choir"

    expect(page).to have_current_path group_path(member.group)
  end
end
