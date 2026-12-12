# An invited member's invitation, resent from their row on the Invited tab and withdrawn from their page.
class Members::InvitationsController < ApplicationController
  include GroupScoped

  # WHY: authorized as `MemberPolicy#create?` on a member with nothing on it but the group, as `Groups::JoinLinksController` is, because resending is inviting again; asked before the lookup, so a member the row does not admit gets one refusal for every id and learns nothing about which are invited.
  def create
    authorize! Member.new(group: @group), to: :create?

    member = @group.members.invited.find(params.expect(:member_id))
    MemberMailer.invitation(member).deliver_later

    redirect_to group_members_path(@group, status: "invited"), notice: "Invitation sent again.", status: :see_other
  end

  # WHY: authorized on the invited member itself, unlike resending, so a column that may not add a person gets the 404 every write on an invited member gets, per docs/AUTHORIZATION.md. Destroying the member leaves their user, so the address can be invited again.
  def destroy
    member = @group.members.preloaded.find(params.expect(:member_id))
    authorize! member, to: :withdraw?

    member.destroy!

    redirect_to group_members_path(@group, Member::Filter::TAB => "invited"), notice: "Invitation to #{member.email} withdrawn.", status: :see_other
  end
end
