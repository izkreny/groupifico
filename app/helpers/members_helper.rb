module MembersHelper
  RoleChoice = Data.define(:name, :label, :description, :implied)

  # The Roles tab's table and the roles form's, styled as one. WHY the body's classes: the last row keeps its divider from `sm` up, written as daisyUI mixes it, as the Status history table does; on a phone the list ends on its last row.
  ROLE_TABLE = {
    heading: "px-0 text-xs font-semibold uppercase tracking-wider text-muted",
    # WHY: the Role column is one width on every screen, so the descriptions start in the same place on the tab and on the roles form whatever the rows hold; 12rem keeps "Members administrator" on one line.
    role: "w-48",
    cell: "px-0 py-3 align-top",
    body: "sm:[&>tr:last-child>td]:border-b sm:[&>tr:last-child>td]:border-[color:color-mix(in_oklch,var(--color-base-content)_5%,transparent)]"
  }.freeze

  def role_table_class(part) = ROLE_TABLE.fetch(part)

  # WHY: whole class names rather than a `badge-#{…}` built from the status, because Tailwind compiles only the names it finds written out.
  STATUS_BADGE_CLASSES = { "invited" => "badge-soft badge-info", "active" => "badge-soft badge-success", "paused" => "badge-soft badge-warning", "inactive" => "badge-ghost" }.freeze

  def member_status_badge(status)
    tag.span status, class: [ "badge badge-sm", STATUS_BADGE_CLASSES.fetch(status) ]
  end

  # The tag a role reads as on the roster and the member screen, per the frames' legend: `owner`,
  # `admin`, `events admin`, `members admin`. Derived rather than listed, so a further module role
  # in `Role::NAMES` gets its tag with no change here.
  def role_tag(name)
    name.sub("administrator", "admin").tr("_", " ")
  end

  # Each role switch's name, label, description, and the narrower names it locks once switched on, in `Role::NAMES` order.
  def role_choices
    Role::NAMES.map do |name|
      role = Role.new(name:)

      RoleChoice.new(name:, label: name.humanize, description: role_description(name), implied: Role::NAMES.select { role.implies?(it) })
    end
  end

  # WHY: `invited` is no choice a status change offers, because a member enters it only by being invited.
  def member_status_choices
    Member.statuses.keys.excluding("invited").map { [ it.capitalize, it ] }
  end

  MEMBER_TABS = { "roles" => [ "Roles", "role" ], "status_history" => [ "Status history", "change" ], "created" => [ "Created", "event" ], "manages" => [ "Manages", "event" ] }.freeze

  # WHY: a tab with nothing in it, or one the member may not see, is not drawn, and a missing, unknown or undrawn `open` opens the first tab drawn rather than answering 404, so every member lands on the same tab. Roles is the exception, drawn at Roles (0) too, so the owner has somewhere to grant a first role and every member page opens on it.
  def member_tabs(group, member, managed_events:, created_events:, status_changes:, open:)
    counts = { "roles" => member.roles.size, "status_history" => status_changes.to_a.size, "created" => created_events.size, "manages" => managed_events.size }.select { |key, count| key == "roles" || count.positive? }
    open = counts.keys.first unless counts.key?(open)

    counts.map do |key, count|
      name, noun = MEMBER_TABS.fetch(key)
      { key:, name:, count:, noun:, path: group_member_path(group, member, tab: key), current: key == open }
    end
  end

  def member_since(member)
    "#{member.invited? ? "Invited" : "Joined"} #{member.started_on.strftime(Member::StatusChange::DATE_FORMAT)}"
  end

  # Each change, newest first, beside the day its period ends: the day before the next newer change starts, and none for the current one, per ADR 0008.
  def status_history_rows(changes)
    changes.each_with_index.map { |change, index| [ change, (changes[index - 1].starts_on.prev_day unless index.zero?) ] }
  end

  # A period as the history row reads it, the shared month and year written once: "Since 14 Sep 2026", "1 Jun – 13 Sep 2026", "8 – 11 Jan 2025".
  def status_period(starts_on, ends_on)
    if ends_on.nil?
      "Since #{starts_on.strftime(Member::StatusChange::DATE_FORMAT)}"
    elsif starts_on == ends_on
      starts_on.strftime(Member::StatusChange::DATE_FORMAT)
    else
      start_format = if starts_on.year != ends_on.year then Member::StatusChange::DATE_FORMAT elsif starts_on.month != ends_on.month then "%-d %b" else "%-d" end
      "#{starts_on.strftime(start_format)} – #{ends_on.strftime(Member::StatusChange::DATE_FORMAT)}"
    end
  end

  # WHY: the invitation's own change is the one that offers invited, so its form shows the status it holds; no other change may become one. An invited member is offered no inactive, which no transition reaches from invited.
  def status_change_choices(change)
    choices = member_status_choices
    choices = choices.reject { it.last == "inactive" } if change.member.invited?
    change.invited? ? [ [ "Invited", "invited" ], *choices ] : choices
  end

  # The start date's rule, stated before anything is refused: the bounds an edited change keeps, or where an added one lands.
  def status_change_starts_on_hint(change)
    name = change.member.full_name

    if change.new_record?
      latest = change.member.status_changes.maximum(:starts_on)
      "Between #{change.starts_on_range.begin.strftime(Member::StatusChange::DATE_FORMAT)} and today. From #{latest.strftime(Member::StatusChange::DATE_FORMAT)} on it becomes #{name}'s current status; earlier, it takes its place between the changes around it."
    else
      range = change.starts_on_range
      bounds = range.begin ? "Between #{range.begin.strftime(Member::StatusChange::DATE_FORMAT)} and #{range.end.strftime(Member::StatusChange::DATE_FORMAT)}, so it stays between the changes around it." : "#{range.end.strftime(Member::StatusChange::DATE_FORMAT)} or earlier."
      change.latest? ? "#{bounds} This is #{name}'s current status." : bounds
    end
  end

  # What removing a change does to the periods around it, which the confirm sheet names before anything goes.
  def status_change_removal_body(change)
    name = change.member.full_name
    before, after = change.predecessor, change.successor

    consequence = if after.nil?
      spots = " Their spots on events that have not ended are taken off, and so are their unanswered ones on events since #{before.starts_on.strftime(Member::StatusChange::DATE_FORMAT)} that are still open to answers." if change.active?
      "#{name} goes back to #{before.status}, as from #{before.starts_on.strftime(Member::StatusChange::DATE_FORMAT)}.#{spots}"
    elsif before&.status == after.status
      "The #{change.status} period goes, and the #{after.status} periods either side of it join into one, #{after.status} since #{before.starts_on.strftime(Member::StatusChange::DATE_FORMAT)}."
    elsif before
      "The #{change.status} period goes, and the #{before.status} one before it runs on until #{after.starts_on.prev_day.strftime(Member::StatusChange::DATE_FORMAT)}."
    else
      "The #{change.status} period goes, and #{name}'s history starts with the #{after.status} one on #{after.starts_on.strftime(Member::StatusChange::DATE_FORMAT)}."
    end

    "#{consequence} This can't be undone."
  end

  # WHY: the members list's head, set here once for the full list and for the next page "Load more" promotes into history, whose head Turbo merges into the list's, dropping what it lacks and swapping what differs. Never snapshotted, as the events list is not, so Back asks the server for the list as it stands rather than restoring the sheet's unapplied picks.
  def members_list_head
    content_for :title, "Members"
    turbo_exempts_page_from_cache
  end

  # WHY: the members list's rows and its "Load more" path, drawn here once for the full list and for the next page "Load more" appends, so a row or a link can never differ between the two renders of one URL.
  def member_rows(members, filter, manages:)
    render partial: "members/member", collection: members, locals: { manages:, oversees: filter.oversees? }
  end

  def next_members_page_path(group, filter, page)
    group_members_path(group, filter.params_with.merge(after: page.next_cursor))
  end

  private
    # WHY: a module role's sentence is derived from its name, as `role_tag` is, so a further module role in `Role::NAMES` gets its description with no change here.
    def role_description(name)
      case name
      when Role::OWNER then "Manages everything, including the group itself and members' roles."
      when "administrator" then "Manages members and events."
      else "Manages the group's #{name.delete_suffix("_administrator")}."
      end
    end
end
