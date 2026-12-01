# A group brought over from another app in one file: the group, its address and its members with their profiles, roles and status history. Nobody is mailed and no status event fires, since a load of years of history is not news to anyone, per ADR 0008.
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
        create_group
        import_members if @errors.empty?
        raise ActiveRecord::Rollback if @errors.any?
      end
    end

    @errors.empty?
  end

  private
    def data = @file.data

    def create_group
      @group = Group.new(data["group"].slice("name", "group_type", "description").merge(address: group_address))
      @errors << "value at `/group` is refused: #{@group.errors.full_messages.to_sentence}" unless @group.save
    end

    def group_address
      if (key = data["group"]["address"])
        Address.new(data["addresses"].find { it["key"] == key }.except("key"))
      end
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
      fill_blanks(profile, attributes)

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

    # WHY: an account that already exists keeps what its owner wrote, and only its blank fields are filled from the file.
    def fill_blanks(profile, attributes)
      %w[ first_name last_name mobile_phone ].each do |attribute|
        profile[attribute] = attributes[attribute] if profile[attribute].blank?
      end
    end
end
