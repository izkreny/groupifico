require "rails_helper"

# The control for `SettleHelper#settle`: each example holds back one thing the wait exists for and proves the wait names it until it arrives, so a wait that has stopped waiting goes red here rather than as a flake somewhere else.
RSpec.describe "Settling the page", type: :system do
  it "waits for the web fonts the page draws with" do
    member = create(:member, :active)
    sign_in_as member.user

    held = visit_holding("*.woff2", group_path(member.group))

    expect { settle(within: 1) }.to raise_error(SettleHelper::Unsettled, /fonts: .*Commissioner/)
    release held
    expect { settle }.not_to raise_error
  end

  it "waits for every Stimulus controller on the page to connect" do
    owner = create(:member, :active, :owner)
    sign_in_as owner.user

    held = visit_holding("*/scroll_to_controller-*.js", group_members_path(owner.group))

    expect { settle(within: 1) }.to raise_error(SettleHelper::Unsettled, /controllers: scroll-to\z/)
    release held
    expect { settle }.not_to raise_error
  end

  it "waits for every finite animation on the page to finish" do
    member = create(:member, :active)
    sign_in_as member.user

    visit group_path(member.group)
    page.execute_script(%(window.held = document.querySelector("main").animate([ { opacity: 1 }, { opacity: 0.99 } ], 60000)))

    expect { settle(within: 1) }.to raise_error(SettleHelper::Unsettled, /animations: an animation\z/)
    page.execute_script("window.held.finish()")
    expect { settle }.not_to raise_error
  end
end
