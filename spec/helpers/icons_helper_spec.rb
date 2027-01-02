require 'rails_helper'

RSpec.describe IconsHelper, type: :helper do
  describe "#icon" do
    it "draws the legend's glyph inline, filled in the surrounding text's colour" do
      expect(helper.icon(:where, class: "size-icon-standalone")).to include(path_of("solid", "map-pin")).and include('fill="currentColor"')
    end

    # Heroicons draws its filled set on its own grid at each size, so each size class takes the drawing made for it.
    it "draws the 20px and 16px sizes from the sets drawn for them" do
      expect([ helper.icon(:where, class: "size-icon-control"), helper.icon(:where, class: "size-icon-inline") ])
        .to match [ including(path_of("mini", "map-pin")), including(path_of("micro", "map-pin")) ]
    end

    # The size class is what picks the drawing, so a call that states none has nothing to draw from. Restoring the gem's own `size-6` default would not help either: it lives in Ruby, where Tailwind's source scanner never reads it.
    it "raises for an icon whose class states no size" do
      expect { helper.icon(:where) }.to raise_error(ArgumentError, /size-icon-standalone/)
    end

    # WHY: a raw step draws the same pixels as its token, so only this refusal keeps a view from drifting back to one.
    it "raises for an icon sized by a raw step rather than a token" do
      expect { helper.icon(:where, class: "size-5") }.to raise_error(ArgumentError, /size-icon-control/)
    end

    it "hides the glyph from assistive technology when nothing labels it" do
      expect(helper.icon(:where, class: "size-icon-inline")).to include('aria-hidden="true"')
      expect(helper.icon(:where, class: "size-icon-inline")).not_to include("aria-label")
    end

    it "names the glyph to assistive technology when a label is passed" do
      expect(helper.icon(:delete, label: "Take off", class: "size-icon-inline")).to include('aria-label="Take off"')
        .and include('role="img"')
        .and include('aria-hidden="false"')
    end

    it "raises for a meaning the legend does not map" do
      expect { helper.icon(:sparkles, class: "size-icon-inline") }.to raise_error(KeyError)
    end
  end

  describe "#status_icon" do
    it "draws the glyph the legend gives an event's status" do
      expect(helper.status_icon(build(:event, status: :canceled), class: "size-icon-standalone")).to include(path_of("solid", "no-symbol"))
    end

    # WHY: GHI-539 AC1. The screens draw an event's status at all three sizes, so each has to reach the archive box's own drawing.
    it "draws a concluded event as an archive box at every size" do
      event = build(:event, status: :concluded)

      expect([ helper.status_icon(event, class: "size-icon-standalone"), helper.status_icon(event, class: "size-icon-control"), helper.status_icon(event, class: "size-icon-inline") ])
        .to match [ including(path_of("solid", "archive-box")), including(path_of("mini", "archive-box")), including(path_of("micro", "archive-box")) ]
    end

    it "raises for a status the legend does not map" do
      event = build(:event, status: "bogus")

      expect { helper.status_icon(event, class: "size-icon-standalone") }.to raise_error(KeyError)
    end
  end

  describe "#answer_icon" do
    it "draws the glyph the legend gives a registration's answer" do
      expect(helper.answer_icon(build(:registration, answer: :maybe), class: "size-icon-standalone")).to include(path_of("solid", "clock"))
    end

    # WHY: GHI-729 AC6. The tally draws it at 16px and an events list row at 20px.
    it "draws an unanswered registration as a question mark circle at the tally's and the row's sizes" do
      registration = build(:registration, answer: :unanswered)

      expect([ helper.answer_icon(registration, class: "size-icon-inline"), helper.answer_icon(registration, class: "size-icon-control") ])
        .to match [ including(path_of("micro", "question-mark-circle")), including(path_of("mini", "question-mark-circle")) ]
    end
  end
end
