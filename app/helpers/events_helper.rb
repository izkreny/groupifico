module EventsHelper
  DATE_FORMAT     = "%a %-d %b"
  TIME_FORMAT     = "%H:%M"
  SEPARATOR       = " – "
  RANGE           = "–"
  DOT             = " · "

  # The Who's coming? tally's colours, which the tally, the roster, the event row and the answer buttons all paint an answer in. Whole class names, so Tailwind finds each one.
  ANSWER_INKS = { "yes" => "text-success", "maybe" => "text-warning", "no" => "text-error" }.freeze

  def answer_ink(answer)
    ANSWER_INKS[answer]
  end

  # The order the reader last chose for an event's list, kept by `Events::RosterOrdersController`, or the one the list starts in.
  def roster_order
    cookies[:roster_order].presence_in(Event::ROSTER_ORDERS) || Event::ROSTER_ORDERS.first
  end

  # Whether that order runs backwards, which a second press of its header chose.
  def roster_descending?
    cookies[:roster_descending] == "true"
  end

  # The card's own two readings of the same schedule: the range a hero card and the detail screen
  # carry, and the start alone that a compact row carries beside the place. Both print in
  # `Time.zone`, which `starts_at` already answers in.
  def event_schedule_range(event)
    if event.same_day?
      "#{day_and_time(event.starts_at)}#{RANGE}#{event.ends_at.strftime(TIME_FORMAT)}"
    else
      "#{day_and_time(event.starts_at)}#{SEPARATOR}#{day_and_time(event.ends_at)}"
    end
  end

  # "Managed by Ben C. · Created by Alice B.", naming only who is still there. `manager` is optional,
  # and `creator_id` carries no foreign key, so removing the member who created an event leaves it
  # pointing at nobody; either half is left out rather than raising, and nil means nobody to name.
  def event_credits(event)
    credits = { "Managed by" => event.manager, "Created by" => event.creator }.filter_map do |role, member|
      next unless member

      # WHY: trimmed rather than wrapped, because the name links to the member's screen, which draws it whole; `inline-block` is what lets a link inside a sentence trim. `7ch` is the widest cap that keeps both names on one line at 390px, measured: `8ch` wraps. From `sm` up the line has room, so the cap lifts there.
      # WHY: a name whose screen is closed to the member looking, such as that of a member who has left, is unlinked and trimmed all the same, though no tap reaches its whole, because the members who may open that screen can tell them the rest.
      name = if allowed_to?(:show?, member)
        trimmed(member.short_name, :a, href: group_member_path(event.group, member), class: "link inline-block max-w-[7ch] sm:max-w-full align-bottom")
      else
        trimmed(member.short_name, class: "inline-block max-w-[7ch] sm:max-w-full align-bottom")
      end

      safe_join([ role, " ", name ])
    end

    safe_join(credits, DOT) if credits.any?
  end

  def event_schedule_start(event)
    day_and_time(event.starts_at)
  end

  # The hero card's first line, which has two readings because the card now draws an event that has
  # already begun. The countdown is `time_ago_in_words`, which measures a distance and never a
  # direction, so pointing it at `starts_at` once the event has started counts the wrong way; while
  # it runs, the distance worth stating is the one to the end.
  #
  # Ahead of the event, a rehearsal or a gig names its category, because the group home draws one card of each and the kicker is what tells them apart; `other` is the category that says nothing, so it keeps "Next up".
  def event_kicker(event)
    if event.ongoing?
      "Happening now#{DOT}ends in #{time_ago_in_words event.ends_at}"
    else
      "Next #{event.other? ? "up" : event.category}#{DOT}in #{time_ago_in_words event.starts_at}"
    end
  end

  # The question in the tense the event is in. An event that has ended and that nobody has
  # concluded is still worth a roster - who actually turned up is the thing worth knowing - and
  # "Are you coming?" about something that finished last week reads as a screen
  # that has not noticed.
  def answer_prompt(event)
    event.ended? ? "Did you go?" : "Are you coming?"
  end

  # What stands in the question's place once a member has said yes or no, in the same tense.
  def answer_statement(registration)
    if registration.event.ended?
      registration.yes? ? "You went" : "You didn’t go"
    else
      registration.yes? ? "You’re coming" : "You’re not coming"
    end
  end

  # Status and category on one line, the way every hero card and detail screen draws them. The
  # category is folded in rather than tagged separately, and `other` is the category that says
  # nothing, so it leaves the status standing alone.
  def event_status_line(event)
    [ event.status.capitalize, (event.category unless event.other?) ].compact.join(" ")
  end

  # TODO: Translate statuses and categories, something like:
  #       `Event.status.map { |status| 18n.t(status, scope: "statuses") }`
  #
  # The third element is the legend meaning `AppFormBuilder#segmented_field` draws a segment as, and
  # every status is one, so the status is its own icon.
  def event_statuses
    Event.statuses.keys.map { [ it.capitalize, it, it ] }
  end

  def event_categories
    Event.categories.keys.map { [ it.capitalize, it ] }
  end

  # Frame 4e's Where row, "Community Hall, Room 2 — Obala 14": the name the group knows the place
  # by, then the street that tells two similar names apart.
  def where_choice_label(address)
    street = [ address.street_name, address.building_number ].compact_blank.join(" ")

    [ address.name, street ].compact_blank.join(" — ")
  end

  # Who may be put in charge: the group's active members, and "nobody" for no manager at all. The
  # event's own manager stays on the list even once their membership is no longer active, because
  # a select with no matching option submits its first one, so leaving them out would hand the
  # event to somebody else on any save. The blank is what `EventsController#foreign_member?` lets
  # through for the model to clear.
  def manager_choices(event)
    members = event.group.members.active.or(event.group.members.where(id: event.manager_id)).preloaded

    members.map { [ it.full_name, it.id ] } + [ [ "nobody", "" ] ]
  end

  # When a requested member was last asked, which the roster's Send again dialog states.
  def response_requested_at(registration)
    "#{time_ago_in_words(registration.answer_requested_at)} ago (#{registration.answer_requested_at.strftime("%-d %b")})"
  end

  # WHY: the events list's head, set here once for the full list and for the next page "Load more" promotes into history, whose head Turbo merges into the list's, dropping what it lacks and swapping what differs. Never snapshotted, so Back asks the server for the list as it stands, the way Fizzy's card list does, rather than restoring the sheet's unapplied picks and a count that answering in place has since redrawn.
  def events_list_head
    content_for :title, "Events"
    turbo_exempts_page_from_cache
  end

  # WHY: the events list's rows and its "Load more" path, drawn here once for the full list and for the next page "Load more" appends, so a row or a link can never differ between the two renders of one URL.
  def event_rows(events, filter)
    safe_join(events.map { render "events/row", event: it, registration: it.registration_for(Current.member), whos_coming: filter.whos_coming? })
  end

  def next_events_page_path(group, filter, page)
    group_events_path(group, filter.params_with.merge(after: page.next_cursor))
  end

  private
    # The day and the clock time of one instant, which is a whole reading on a compact row and
    # half of one in a range. Private because no view states an instant: a view states an event,
    # and which end of it the two readings above decide.
    def day_and_time(at)
      "#{at.strftime(DATE_FORMAT)}#{DOT}#{at.strftime(TIME_FORMAT)}"
    end
end
