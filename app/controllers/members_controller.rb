class MembersController < ApplicationController
  # WHY: the frame "Load more" loads into on a tab that pages, which `index` answers with the next page alone.
  NEXT_PAGE = "members_next_page".freeze

  # WHY: what each action reads off the member it finds, measured on #610, so no action fetches what its response never draws. `group` is on neither, because a member found through `@group.members` already holds it; `destroy` reads nothing here, because the member preloads what its own guard and cascade read.
  PRELOADS = { show: %i[ user profile roles ], destroy: [] }.freeze

  include GroupScoped
  include OwnerlessGroupRefusal

  before_action :set_member, only: %i[ show destroy ]

  def index
    authorize! @group, to: :show?

    # WHY: `Member::Filter` picks the tab and every filter from its own literals, as `Event::Filter` does for the events list. Invited and Inactive are `MemberPolicy#oversee?` reads, asked of a member with nothing on it but the group, and a reader not offered them gets the Active list rather than a refusal, the way an unknown event list degrades to Upcoming.
    @filter = Member::Filter.from(Current.member, params, oversees: allowed_to?(:oversee?, Member.new(group: @group)))

    members = authorized_scope(@group.members)
    @members = @filter.apply(members).preloaded.alphabetically
    @page = Member::Page.new(@members, after: params[:after]) if @filter.paged?

    # WHY: keyed on the frame's own id rather than on `turbo_frame_request?`, because the filter sheet's count is a frame on this same URL and needs the whole list's response to find its own frame in, and on the tab paging, since no other tab draws the frame.
    if @page && turbo_frame_request_id == NEXT_PAGE
      render :next_page, layout: "promoted_frame"
    else
      @counts = @filter.counts(members)
    end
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

  # WHY: invited and holding no role whatever the form posts, because an invitation asks for an address and nothing else; a role is granted on their Roles tab and a status changes on their history, before their Join or after it.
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
      @member = @group.members.includes(PRELOADS.fetch(action_name.to_sym)).find(params.expect(:id))
    end
end
