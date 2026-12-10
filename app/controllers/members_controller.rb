class MembersController < ApplicationController
  include GroupScoped
  include OwnerlessGroupRefusal

  before_action :set_member, only: %i[ show destroy ]

  def index
    authorize! @group, to: :show?

    # WHY: `Member::Filter` picks the tab and every filter from its own literals, as `Event::Filter` does for the events list. Invited and Inactive are `MemberPolicy#oversee?` reads, asked of a member with nothing on it but the group, and a reader not offered them gets the Active list rather than a refusal, the way an unknown event list degrades to Upcoming.
    @filter = Member::Filter.from(Current.member, params, oversees: allowed_to?(:oversee?, Member.new(group: @group)))

    members = authorized_scope(@group.members)
    @counts = @filter.counts(members)
    @members = @filter.apply(members).preloaded.alphabetically
  end

  def show
    authorize! @member

    @managed_events = @member.managed_events.order(:starts_at)
    @created_events = @member.created_events.order(:starts_at)
    @status_changes = @member.status_changes.order(starts_on: :desc).includes(updater: :profile) if allowed_to?(:index?, Member::StatusChange.new(member: @member))
  end

  def new
    @member = @group.members.new

    authorize! @member
  end

  # WHY: invited and holding no role whatever the form posts, because an invitation asks for an address and nothing else and the invitee is let in by their own Join; a role is granted on the member's roles form once they have joined, and a status changes on their history.
  def create
    @member = @group.members.new(email: params.expect(member: [ :email ])[:email], status: :invited)

    authorize! @member

    # WHY: sent from here rather than from a callback on `Member`, which would also mail every owner
    # `Group#add_owner` makes for themselves when they start a group.
    if @member.save
      MemberMailer.invitation(@member).deliver_later

      # WHY: the Invited tab rather than the invitee's own page, so whoever invited sees where an invitee waits until they join, beside the others still waiting.
      redirect_to group_members_path(@group, Member::Filter::TAB => "invited"),
        notice: { text: "Invitation sent to %{link}.", link: @member.email, url: group_member_path(@group, @member) }
    else
      render :new, status: :unprocessable_content
    end
  end

  def destroy
    authorize! @member

    @member.destroy!

    redirect_to group_members_path(@group),
      notice: "Member was successfully destroyed.",
      status: :see_other
  end

  private
    def set_member
      @member = @group.members.preloaded.find(params.expect(:id))
    end
end
