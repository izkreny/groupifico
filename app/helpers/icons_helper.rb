# One Heroicons name per meaning the wireframes' icon legend fixes, so a view names what it means and never a glyph.
module IconsHelper
  # The legend's whole mapping. A meaning absent from here is not an icon this application draws, which is what `fetch` below turns into a failure rather than a blank.
  ICONS = {
    # Event.statuses
    unconfirmed: "question-mark-circle",
    confirmed: "check-badge",
    # WHY: the legend draws a shield, which reads as verified or protected, where an archive box says done and put away.
    concluded: "archive-box",
    canceled: "no-symbol",

    # Registration.answers
    unanswered: "question-mark-circle",
    yes: "check-circle",
    maybe: "clock",
    no: "minus-circle",

    # Filling an event's list: holding a place on it, and requesting a response.
    reserved: "bookmark",
    response_requested: "paper-airplane",

    # Facts an event card states.
    when: "calendar",
    where: "map-pin",

    # Actions on a record.
    new: "plus",
    edit: "pencil-square",
    duplicate: "document-duplicate",
    delete: "trash",
    save: "check",
    nothing_to_save: "no-symbol",
    cancel: "x-mark",
    dismiss: "x-mark",

    # WHY: a sortable header draws both, as one icon, and inks the one the list runs by, so an unsorted header reads as not sorted rather than as a direction.
    sort_ascending: "arrow-long-up",
    sort_descending: "arrow-long-down",

    # The emailed-link pages' one button, which spends the link. The same glyph as `save` because frames 10a and 10b draw the check on it.
    confirm: "check",

    # Navigation. Chevrons only - the legend has no arrow glyph.
    back: "chevron-left",
    go_to: "chevron-right",
    disclose: "chevron-down",
    close_panel: "chevron-up",

    # The three tabs. `events` and `when` are the same glyph because the legend gives the calendar both meanings.
    home: "home",
    events: "calendar",
    members: "users",

    # Reaching a person, and reaching the group.
    call: "phone",
    email: "envelope",
    add_member: "user-plus",
    send_invite: "paper-airplane",
    invite_link: "link",
    # WHY: the legend draws none of the join link's own actions, so they are Heroicons' own; `regenerate` is `resend`'s glyph under its own meaning, because minting a new link is not sending one again.
    copy: "clipboard-document",
    regenerate: "arrow-path",
    copied: "check",

    # States the reader is told about. The four alert kinds are named as daisyUI names them, so `shared/_alert` draws the kind it colours.
    success: "check-circle",
    info: "information-circle",
    warning: "exclamation-triangle",
    error: "no-symbol",
    signed_out: "lock-closed",
    resend: "arrow-path",

    # WHY: the legend draws neither of the Me menu's own rows, so both are Heroicons' own; `profile` is not `edit` because the menu will hold more than one thing a member edits about themselves.
    profile: "user",
    sign_out: "arrow-right-start-on-rectangle",

    # WHY: the legend draws none of the feedback screens' glyphs, so they are Heroicons' own, as design C on #405 draws them.
    feedback: "chat-bubble-left-ellipsis",
    send: "paper-airplane",
    remove: "x-mark",
    return: "arrow-uturn-left",

    # WHY: the legend draws none of the events filter's glyphs, so they are Heroicons' own: a funnel because the sheet narrows the list rather than configures it.
    filter: "funnel",
    apply: "check",

    # WHY: the legend draws no glyph for a tab row that scrolls, so they are Heroicons' own, the chevrons `back` and `go_to` draw under meanings of their own, since sliding a row is not leaving the screen.
    scroll_left: "chevron-left",
    scroll_right: "chevron-right"
  }.freeze

  # Heroicons' filled set for each size class the app draws: solid, mini and micro are drawn on their own 24, 20 and 16px grids, where its outline set exists at 24px alone.
  VARIANTS = { "size-icon-standalone" => "solid", "size-icon-control" => "mini", "size-icon-inline" => "micro" }.freeze

  # Draws a legend meaning. Decorative by default, because an icon beside its own label is read twice otherwise; pass `label:` where the icon is the only thing a control says.
  #
  # The size class picks the drawing, so a call without one of `VARIANTS`' sizes raises rather than drawing a glyph at a size it was not made for.
  def icon(meaning, label: nil, **options)
    variant = VARIANTS.values_at(*options[:class].to_s.split).compact.first or
      raise ArgumentError, "icon #{meaning.inspect} needs one of #{VARIANTS.keys.join(", ")} in its class"

    super(ICONS.fetch(meaning.to_sym), variant:, **accessible_attributes(label), **options)
  end

  # Draws the icon for whatever the record's status is. An unknown status raises through `ICONS.fetch`, because a status nobody mapped is a gap in the legend rather than a row that quietly loses its glyph.
  def status_icon(record, **options)
    icon(record.status, **options)
  end

  def answer_icon(registration, **options)
    icon(registration.answer, **options)
  end

  private
    def accessible_attributes(label)
      return { aria_hidden: "true" } if label.blank?

      { aria_hidden: "false", role: "img", aria_label: label }
    end
end
