require 'rails_helper'

RSpec.describe "Members::Invitations", type: :request do
  describe "POST /groups/:group_id/members/:member_id/invitation" do
    context "when not signed in" do
      it "redirects to the sign-in page and sends nothing" do
        invitee = create(:member, :invited)

        expect { post group_member_invitation_path(invitee.group, invitee) }.not_to have_enqueued_mail

        expect(response).to redirect_to new_session_path
      end
    end

    context "when signed in as a non-member" do
      it "returns 404 and sends nothing" do
        invitee = create(:member, :invited)
        sign_in_as create(:user)

        expect { post group_member_invitation_path(invitee.group, invitee) }.not_to have_enqueued_mail

        expect(response).to have_http_status :not_found
      end
    end

    # The *Add a person* row, one context per column, because resending is inviting again.
    context "when signed in as an owner" do
      it "sends the invited member their invitation again and returns to the Invited tab" do
        actor   = create(:member, :active, :owner)
        invitee = create(:member, :invited, group: actor.group)
        sign_in_as actor.user

        expect { post group_member_invitation_path(actor.group, invitee) }
          .to have_enqueued_mail(MemberMailer, :invitation).with(invitee)

        expect(response).to redirect_to group_members_path(actor.group, status: "invited")
      end
    end

    context "when signed in as an administrator" do
      it "sends the invited member their invitation again and returns to the Invited tab" do
        actor   = create(:member, :active, :administrator)
        invitee = create(:member, :invited, group: actor.group)
        sign_in_as actor.user

        expect { post group_member_invitation_path(actor.group, invitee) }
          .to have_enqueued_mail(MemberMailer, :invitation).with(invitee)

        expect(response).to redirect_to group_members_path(actor.group, status: "invited")
      end
    end

    context "when signed in as a members administrator" do
      it "sends the invited member their invitation again and returns to the Invited tab" do
        actor   = create(:member, :active, :members_administrator)
        invitee = create(:member, :invited, group: actor.group)
        sign_in_as actor.user

        expect { post group_member_invitation_path(actor.group, invitee) }
          .to have_enqueued_mail(MemberMailer, :invitation).with(invitee)

        expect(response).to redirect_to group_members_path(actor.group, status: "invited")
      end
    end

    context "when signed in as an events administrator" do
      it "refuses and sends nothing" do
        actor   = create(:member, :active, :events_administrator)
        invitee = create(:member, :invited, group: actor.group)
        sign_in_as actor.user

        expect { post group_member_invitation_path(actor.group, invitee) }.not_to have_enqueued_mail

        expect(response).to redirect_to root_path
      end
    end

    context "when signed in as a member holding no role" do
      it "refuses alike for an invited member and an id nobody holds, sending nothing" do
        actor   = create(:member, :active)
        invitee = create(:member, :invited, group: actor.group)
        sign_in_as actor.user

        expect { post group_member_invitation_path(actor.group, invitee) }.not_to have_enqueued_mail
        expect(response).to redirect_to root_path

        post group_member_invitation_path(actor.group, 0)
        expect(response).to redirect_to root_path
      end
    end

    context "when signed in as a paused owner" do
      it "refuses, because resending is a write, and sends nothing" do
        actor   = create(:member, :paused, :owner)
        invitee = create(:member, :invited, group: actor.group)
        sign_in_as actor.user

        expect { post group_member_invitation_path(actor.group, invitee) }.not_to have_enqueued_mail

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
      end
    end

    context "when the member has already joined" do
      it "returns 404 and sends nothing" do
        actor  = create(:member, :active, :owner)
        member = create(:member, :active, group: actor.group)
        sign_in_as actor.user

        expect { post group_member_invitation_path(actor.group, member) }.not_to have_enqueued_mail

        expect(response).to have_http_status :not_found
      end
    end
  end

  describe "DELETE /groups/:group_id/members/:member_id/invitation" do
    context "when not signed in" do
      it "redirects to the sign-in page and keeps the invited member" do
        invitee = create(:member, :invited)

        expect { delete group_member_invitation_path(invitee.group, invitee) }.not_to change(Member, :count)

        expect(response).to redirect_to new_session_path
      end
    end

    context "when signed in as a non-member" do
      it "returns 404 and keeps the invited member" do
        invitee = create(:member, :invited)
        sign_in_as create(:user)

        expect { delete group_member_invitation_path(invitee.group, invitee) }.not_to change(Member, :count)

        expect(response).to have_http_status :not_found
      end
    end

    # WHY: #537 AC1, the *Add a person* row, one context per column, because withdrawing is theirs.
    context "when signed in as an owner" do
      it "withdraws the invitation and returns to the Invited tab" do
        actor   = create(:member, :active, :owner)
        invitee = create(:member, :invited, group: actor.group)
        sign_in_as actor.user

        delete group_member_invitation_path(actor.group, invitee)

        expect(Member.exists?(invitee.id)).to be false
        expect(response).to redirect_to group_members_path(actor.group, status: "invited")
        expect(flash[:notice]).to eq "Invitation to #{invitee.email} withdrawn."
      end

      # WHY: #537 AC2, the invitee's link reaches the join page, which answers a user with no membership 404.
      it "leaves the invitee's join page answering 404" do
        actor   = create(:member, :active, :owner)
        invitee = create(:member, :invited, group: actor.group)
        sign_in_as actor.user
        delete group_member_invitation_path(actor.group, invitee)

        sign_in_as invitee.user
        get group_invitation_path(actor.group)

        expect(response).to have_http_status :not_found
      end

      # WHY: #537 AC3.
      it "keeps the invitee's user, so the same address can be invited again" do
        actor   = create(:member, :active, :owner)
        invitee = create(:member, :invited, group: actor.group)
        sign_in_as actor.user
        delete group_member_invitation_path(actor.group, invitee)
        expect(User.exists?(invitee.user_id)).to be true

        expect { post group_members_path(actor.group), params: { member: { email: invitee.email } } }
          .to change { actor.group.members.invited.where(user_id: invitee.user_id).count }.from(0).to(1)
      end
    end

    context "when signed in as an administrator" do
      it "withdraws the invitation and returns to the Invited tab" do
        actor   = create(:member, :active, :administrator)
        invitee = create(:member, :invited, group: actor.group)
        sign_in_as actor.user

        delete group_member_invitation_path(actor.group, invitee)

        expect(Member.exists?(invitee.id)).to be false
        expect(response).to redirect_to group_members_path(actor.group, status: "invited")
      end
    end

    context "when signed in as a members administrator" do
      it "withdraws the invitation and returns to the Invited tab" do
        actor   = create(:member, :active, :members_administrator)
        invitee = create(:member, :invited, group: actor.group)
        sign_in_as actor.user

        delete group_member_invitation_path(actor.group, invitee)

        expect(Member.exists?(invitee.id)).to be false
        expect(response).to redirect_to group_members_path(actor.group, status: "invited")
      end
    end

    # WHY: #537 AC4, refused with the 404 every write on an invited member gets from a column that may not add a person.
    context "when signed in as an events administrator" do
      it "returns 404 and keeps the invited member" do
        actor   = create(:member, :active, :events_administrator)
        invitee = create(:member, :invited, group: actor.group)
        sign_in_as actor.user

        delete group_member_invitation_path(actor.group, invitee)

        expect(response).to have_http_status :not_found
        expect(Member.exists?(invitee.id)).to be true
      end
    end

    context "when signed in as a member holding no role" do
      it "returns 404 and keeps the invited member" do
        actor   = create(:member, :active)
        invitee = create(:member, :invited, group: actor.group)
        sign_in_as actor.user

        delete group_member_invitation_path(actor.group, invitee)

        expect(response).to have_http_status :not_found
        expect(Member.exists?(invitee.id)).to be true
      end
    end

    context "when signed in as a paused owner" do
      it "refuses, because withdrawing is a write, and keeps the invited member" do
        actor   = create(:member, :paused, :owner)
        invitee = create(:member, :invited, group: actor.group)
        sign_in_as actor.user

        delete group_member_invitation_path(actor.group, invitee)

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
        expect(Member.exists?(invitee.id)).to be true
      end
    end

    context "when the member has already joined" do
      it "refuses and keeps the member" do
        actor  = create(:member, :active, :owner)
        member = create(:member, :active, group: actor.group)
        sign_in_as actor.user

        delete group_member_invitation_path(actor.group, member)

        expect(response).to redirect_to root_path
        expect(Member.exists?(member.id)).to be true
      end
    end
  end
end
