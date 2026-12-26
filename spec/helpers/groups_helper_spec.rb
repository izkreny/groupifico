require "rails_helper"

RSpec.describe GroupsHelper, type: :helper do
  describe "#group_type_choices" do
    it "offers the three types in the order frame 2e fixes, not the enum's" do
      expect(helper.group_type_choices).to eq [ [ "Choir", "choir" ], [ "Band", "band" ], [ "General", "general" ] ]
    end

    # The check that replaces a sorting hook for a fourth type: the only screen that sets
    # `group_type` reads this list, so a type added to `Group` and not placed here would simply
    # never be offered. Watched failing with `choir` removed from the list.
    it "covers every type the model defines" do
      expect(helper.group_type_choices.map(&:last)).to match_array Group.group_types.keys
    end
  end

  describe "#members_line" do
    # WHY: GHI-682 AC2.
    it "says everyone is active when nobody is paused" do
      expect(helper.members_line({ "active" => 14 })).to eq '14 members <span class="text-muted">(all active)</span>'
    end

    # WHY: GHI-682 AC3.
    it "is the bare count for a group of one" do
      expect(helper.members_line({ "active" => 1 })).to eq "1 member"
    end

    # WHY: GHI-682 RF1. The statuses come from `Member.current`, so one added to that scope is counted and named with no change here.
    it "counts and names every status it is given" do
      expect(helper.members_line({ "active" => 2, "invited" => 1 })).to eq '3 members <span class="text-muted">(2 active, 1 invited)</span>'
    end
  end
end
