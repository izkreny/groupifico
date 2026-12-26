module GroupsHelper
  # The segmented control's order is frame 2e's, not the enum's. The enum lists `general` first
  # because it is what `Brand` answers for an unbranded domain; the control reads better with the
  # two named types first and the catch-all last.
  SEGMENT_ORDER = %w[ choir band general ].freeze

  # The list itself, with no arithmetic for a type nobody has scheduled. A type added to `Group`
  # and not placed here would go unoffered by the only screen that sets the attribute, so the
  # helper spec asserts this list covers the enum: the miss fails the suite rather than the screen.
  def group_type_choices
    SEGMENT_ORDER.map { [ it.capitalize, it ] }
  end

  # WHY: a group of one says nothing about status, because its only member is always active: a group never loses its last active owner.
  def members_line(counts)
    total = counts.values.sum

    if total == 1
      "1 member"
    else
      breakdown = counts["active"] == total ? "all active" : counts.map { |status, count| "#{count} #{status}" }.join(", ")
      safe_join [ "#{total} members ", tag.span("(#{breakdown})", class: "text-muted") ]
    end
  end
end
