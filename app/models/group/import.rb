# A group brought over from another app in one file: the group, its addresses, its members with their profiles, roles and status history, and its events with their registrations. Nobody is mailed and no status event fires, since a load of years of history is not news to anyone, per ADR 0008.
class Group::Import
  attr_reader :errors, :group

  def initialize(json)
    @file   = Group::ImportFile.new(json)
    @errors = []
  end

  # WHY: one refusal rolls every write back, so a file is either imported whole or fixed and run again, and a second run of a whole import is refused for the group it created.
  def save
    @errors = @file.errors.dup
    @errors << "value at `/group/name` names a group that already exists" if @errors.empty? && Group.exists?(name: data["group"]["name"])

    if @errors.empty?
      Group.transaction do
        create_addresses
        create_group if @errors.empty?
        import_members if @errors.empty?
        import_events if @errors.empty?
        raise ActiveRecord::Rollback if @errors.any?
      end
    end

    @errors.empty?
  end

  private
    def data = @file.data

    # WHY: one record per key, so the group and every event naming a place share it, as they do when the place is picked in the app.
    def create_addresses
      @addresses = data["addresses"].each_with_index.to_h do |attributes, index|
        address = Address.new(attributes.except("key"))
        @errors << "value at `/addresses/#{index}` is refused: #{address.errors.full_messages.to_sentence}" unless address.save
        [ attributes["key"], address ]
      end
    end

    def create_group
      @group = Group.new(data["group"].slice("name", "group_type", "description").merge(address: @addresses[data["group"]["address"]]))
      @errors << "value at `/group` is refused: #{@group.errors.full_messages.to_sentence}" unless @group.save
    end

    # WHY: the updater goes first, since every other member's changes name them.
    def import_members
      updater, others = data["members"].each_with_index.partition { |member, _| member.equal?(@file.updater) }
      (updater + others).each { |member, index| import_member(member, index) }
    end

    # WHY: the member is created with their first change, so the audit trail's own row for a new member is that change rather than one dated today, and dated from its day, which a member page shows as the day they joined; the later changes and the status they end on are written directly, which fires no event and lets a sole owner carry a past inactive spell, per ADR 0008.
    def import_member(attributes, index)
      first, *later = @file.history(attributes)
      member  = @group.members.build(email: attributes["email"], status: first.status, status_starts_on: first.starts_on, created_at: first.starts_on.beginning_of_day, roles: roles(attributes))
      member.status_updater = @updater ||= member
      profile = member.user.profile || member.user.build_profile
      profile.fill_blanks(attributes)

      if profile.valid? && member.save && profile.save
        later.each { member.status_changes.create!(status: it.status, starts_on: it.starts_on, updater: @updater) }
        member.update_column(:status, later.last.status) if later.any?
      else
        @errors << "value at `/members/#{index}` is refused: #{(member.errors.full_messages + profile.errors.full_messages).uniq.to_sentence}"
      end
    end

    def roles(attributes)
      attributes.fetch("roles", []).map { Role.new(name: it) }
    end

    def import_events
      data["events"].each_with_index { |attributes, index| import_event(attributes, index) }
    end

    # WHY: the file's times carry their UTC offset, so each is stored as the moment it names and `config.time_zone` only shows it. The registrations are inserted rather than created, since an answer on a concluded or canceled event, or a maybe on an ended one, is history the app's own answer rules would refuse.
    def import_event(attributes, index)
      event = @group.events.build(attributes.slice("category", "status", "name", "description", "starts_at", "ends_at")
        .merge(address: @addresses[attributes["address"]], creator: member(attributes["creator"]), manager: member(attributes["manager"])))

      if event.save
        registrations = attributes.fetch("registrations", []).map { { member_id: member(it["member"]).id, status: it["status"] } }
        event.registrations.insert_all!(registrations) if registrations.any?
      else
        @errors << "value at `/events/#{index}` is refused: #{event.errors.full_messages.to_sentence}"
      end
    end

    # WHY: found as `User` stores an email, which is how the file check matched the same address.
    def member(email)
      @members ||= @group.members.index_by { it.user.email }
      @members[User.normalize_value_for(:email, email)] if email
    end
end
