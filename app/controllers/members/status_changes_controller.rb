class Members::StatusChangesController < ApplicationController
  include GroupScoped

  before_action :set_member
  before_action :set_status_change, only: %i[ edit update destroy ]

  def new
    @status_change = Member::StatusChange.new(member: @member, starts_on: Date.current)

    authorize! @status_change
  end

  def create
    @status_change = Member::StatusChange.new(member: @member, **status_change_params)

    authorize! @status_change

    if @status_change.add
      redirect_to group_member_path(@group, @member, tab: "status_history"), notice: "Status change was successfully added.", status: :see_other
    else
      render :new, status: :unprocessable_content
    end
  end

  def edit
    authorize! @status_change
  end

  def update
    authorize! @status_change

    if @status_change.revise(**status_change_params)
      redirect_to group_member_path(@group, @member, tab: "status_history"), notice: "Status change was successfully updated.", status: :see_other
    else
      render :edit, status: :unprocessable_content
    end
  end

  def destroy
    authorize! @status_change

    if @status_change.remove
      redirect_to group_member_path(@group, @member, tab: "status_history"), notice: "Status change was successfully removed.", status: :see_other
    else
      redirect_to group_member_path(@group, @member, tab: "status_history"), alert: @status_change.errors.full_messages.to_sentence, status: :see_other
    end
  end

  private
    def set_member
      @member = @group.members.preloaded.find(params.expect(:member_id))
    end

    def set_status_change
      @status_change = @member.status_changes.find(params.expect(:id))
    end

    def status_change_params
      params.expect(member_status_change: [ :status, :starts_on ]).to_h.symbolize_keys
    end
end
