require "rails_helper"

RSpec.describe "Members::Roles", type: :request do
  def role_names(member) = member.reload.roles.map(&:name).sort

  describe "GET /groups/:group_id/members/:member_id/roles/edit" do
    context "when not signed in" do
      it "redirects to the sign-in page" do
        member = create(:member, :active)

        get edit_group_member_roles_path(member.group, member)

        expect(response).to redirect_to new_session_path(return_to: request.fullpath)
      end
    end

    context "when signed in as an owner" do
      # WHY: GHI-547 AC4.
      it "offers a switch per role, on for the roles the member holds, Cancel, and No changes to save drawn disabled" do
        actor  = create(:member, :active, :owner)
        target = create(:member, :active, :events_administrator, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_member_roles_path(target.group, target)

        form = Nokogiri::HTML(response.body).at_css("main form[action='#{group_member_roles_path(target.group, target)}']")
        switches = form.css("input[type=checkbox][role=switch][name='member[roles][]']")
        expect(switches.map { [ it["value"], it["checked"].present? ] }).to eq [ [ "owner", false ], [ "administrator", false ], [ "events_administrator", true ], [ "members_administrator", false ] ]
        expect(form.css("tbody tr td:first-child label").map(&:text)).to eq [ "Owner", "Administrator", "Events administrator", "Members administrator" ]
        save = form.at_css("button[type=submit]")
        expect([ form.css("a.btn").map { it.text.squish }, save["disabled"].present?, save.at_css("[data-unsaved-changes-target=clean]:not([hidden])").text.squish, save.at_css("[data-unsaved-changes-target=dirty][hidden]").text.squish ]).to eq [ [ "Cancel" ], true, "No changes to save", "Save changes" ]
      end

      # WHY: GHI-547 AC4; each switch is described by its role's cell alone, which holds the note naming what includes it, empty until a broader role locks it, and each row names the narrower roles it locks.
      it "describes each switch with its role's sentence and names the narrower roles it implies" do
        actor = create(:member, :active, :owner)
        sign_in_as(actor.user)

        get edit_group_member_roles_path(actor.group, actor)

        html = Nokogiri::HTML(response.body)
        descriptions = html.css("main input[role=switch]").map { it["aria-describedby"].split.map { |id| html.at_css("##{id}").text.squish } }
        implied = html.css("main [data-role-implications-target=role]").map { JSON.parse(it["data-implies"]) }
        expect(descriptions).to eq [ [ "Manages everything, including the group itself and members' roles." ], [ "Manages members and events." ], [ "Manages the group's events." ], [ "Manages the group's members." ] ]
        expect(implied).to eq [ %w[administrator events_administrator members_administrator], %w[events_administrator members_administrator], [], [] ]
      end

      # WHY: #586 AC3, the warning standing in for a refusal until #673.
      it "warns that an invited member who has never signed in has not verified their address" do
        actor   = create(:member, :active, :owner)
        invitee = create(:member, :invited, group: actor.group, user: create(:user, first_signed_in_at: nil))
        sign_in_as(actor.user)

        get edit_group_member_roles_path(actor.group, invitee)

        expect(Nokogiri::HTML(response.body).css("main .alert-warning").map { it.text.squish }).to eq [ "#{invitee.full_name} has never signed in, so email address #{invitee.email} is not verified yet." ]
      end

      # WHY: #586 AC4.
      it "draws no warning for an invited member who has signed in before" do
        actor   = create(:member, :active, :owner)
        invitee = create(:member, :invited, group: actor.group, user: create(:user, first_signed_in_at: 1.day.ago))
        sign_in_as(actor.user)

        get edit_group_member_roles_path(actor.group, invitee)

        expect(Nokogiri::HTML(response.body).css("main .alert-warning")).to be_empty
      end

      # WHY: #586 AC4, a joined member who never signed in, as an imported one is.
      it "draws no warning for a joined member who has never signed in" do
        actor  = create(:member, :active, :owner)
        member = create(:member, :active, group: actor.group, user: create(:user, first_signed_in_at: nil))
        sign_in_as(actor.user)

        get edit_group_member_roles_path(actor.group, member)

        expect(Nokogiri::HTML(response.body).css("main .alert-warning")).to be_empty
      end
    end

    context "when signed in as an administrator" do
      # WHY: GHI-547 AC7; every column but the owner's is refused the form, so nobody is offered switches whose save is refused.
      it "refuses the form" do
        actor  = create(:member, :active, :administrator)
        target = create(:member, :active, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_member_roles_path(target.group, target)

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
      end
    end

    context "when signed in as a members administrator" do
      # WHY: GHI-547 AC7.
      it "refuses the form" do
        actor  = create(:member, :active, :members_administrator)
        target = create(:member, :active, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_member_roles_path(target.group, target)

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
      end
    end

    context "when signed in as an events administrator" do
      # WHY: GHI-547 AC7.
      it "refuses the form" do
        actor  = create(:member, :active, :events_administrator)
        target = create(:member, :active, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_member_roles_path(target.group, target)

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
      end
    end

    context "when signed in as a member holding no role" do
      # WHY: GHI-547 AC7.
      it "refuses the form" do
        actor  = create(:member, :active)
        target = create(:member, :active, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_member_roles_path(target.group, target)

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
      end
    end

    context "when signed in as a paused owner" do
      # WHY: GHI-547 AC7.
      it "refuses the form" do
        actor  = create(:member, :paused, :owner)
        target = create(:member, :active, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_member_roles_path(target.group, target)

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
      end
    end
  end

  describe "PATCH /groups/:group_id/members/:member_id/roles" do
    context "when not signed in" do
      it "redirects to the sign-in page and changes nothing" do
        member = create(:member, :active)

        patch group_member_roles_path(member.group, member), params: { member: { roles: [ "administrator" ] } }

        expect(response).to redirect_to new_session_path
        expect(member.reload.roles).to be_empty
      end
    end

    context "when signed in as a non-member" do
      it "returns 404 and changes nothing" do
        member = create(:member, :active)
        sign_in_as(create(:user))

        patch group_member_roles_path(member.group, member), params: { member: { roles: [ "administrator" ] } }

        expect(response).to have_http_status :not_found
        expect(member.reload.roles).to be_empty
      end
    end

    context "when signed in as an owner" do
      # WHY: GHI-547 AC5.
      it "grants the roles ticked and revokes the ones left out, back on the member page" do
        owner  = create(:member, :active, :owner)
        member = create(:member, :active, :events_administrator, group: owner.group)
        sign_in_as(owner.user)

        patch group_member_roles_path(owner.group, member), params: { member: { roles: [ "", "members_administrator" ] } }

        expect(response).to redirect_to group_member_path(owner.group, member)
        expect(flash[:notice]).to eq "Roles were successfully updated."
        expect(role_names(member)).to eq [ "members_administrator" ]
      end

      # WHY: GHI-547 AC5.
      it "revokes every role when the save posts none" do
        owner  = create(:member, :active, :owner)
        member = create(:member, :active, :administrator, group: owner.group)
        sign_in_as(owner.user)

        patch group_member_roles_path(owner.group, member), params: { member: { roles: [ "" ] } }

        expect(response).to redirect_to group_member_path(owner.group, member)
        expect(member.reload.roles).to be_empty
      end

      # WHY: GHI-547 AC5.
      it "makes another member an owner" do
        owner  = create(:member, :active, :owner)
        member = create(:member, :active, group: owner.group)
        sign_in_as(owner.user)

        patch group_member_roles_path(owner.group, member), params: { member: { roles: [ "", "owner" ] } }

        expect(member.reload).to be_owner
      end

      it "grants a role posted twice exactly once" do
        owner  = create(:member, :active, :owner)
        member = create(:member, :active, group: owner.group)
        sign_in_as(owner.user)

        patch group_member_roles_path(owner.group, member), params: { member: { roles: [ "administrator", "administrator" ] } }

        expect(role_names(member)).to eq [ "administrator" ]
      end

      it "refuses a posted role name outside the vocabulary, leaving the roles alone" do
        owner  = create(:member, :active, :owner)
        member = create(:member, :active, :administrator, group: owner.group)
        sign_in_as(owner.user)

        patch group_member_roles_path(owner.group, member), params: { member: { roles: [ "bogus" ] } }

        expect(response).to have_http_status :unprocessable_content
        expect(role_names(member)).to eq [ "administrator" ]
      end

      # WHY: GHI-358 AC2, a request sent anyway, since the form's locked switches post the broader role alone.
      it "refuses a posted role another posted role implies, leaving the roles alone" do
        owner  = create(:member, :active, :owner)
        member = create(:member, :active, :administrator, group: owner.group)
        sign_in_as(owner.user)

        patch group_member_roles_path(owner.group, member), params: { member: { roles: %w[ owner administrator ] } }

        expect(response).to have_http_status :unprocessable_content
        expect(role_names(member)).to eq [ "administrator" ]
      end

      it "saves the roles they already hold on their own page, as the group's only owner" do
        owner = create(:member, :active, :owner)
        sign_in_as(owner.user)

        patch group_member_roles_path(owner.group, owner), params: { member: { roles: [ "", "owner" ] } }

        expect(flash[:alert]).to be_nil
        expect(flash[:notice]).to eq "Roles were successfully updated."
      end

      # WHY: GHI-547 AC6.
      it "refuses to revoke the owner role from the group's last active owner, with a message" do
        owner = create(:member, :active, :owner)
        sign_in_as(owner.user)

        patch group_member_roles_path(owner.group, owner), params: { member: { roles: [ "" ] } }

        expect(response).to redirect_to group_member_path(owner.group, owner)
        expect(flash[:alert]).to eq "A group must always have an owner."
        expect(role_names(owner)).to eq [ "owner" ]
      end

      # WHY: GHI-547 AC6, a grant posted beside the refused revoke lands neither.
      it "changes nothing when a grant comes in the same save as revoking the last active owner" do
        owner = create(:member, :active, :owner)
        sign_in_as(owner.user)

        patch group_member_roles_path(owner.group, owner), params: { member: { roles: [ "", "administrator" ] } }

        expect(flash[:alert]).to eq "A group must always have an owner."
        expect(role_names(owner)).to eq [ "owner" ]
      end

      # WHY: GHI-547 AC7.
      it "changes the roles of a member who has left" do
        owner  = create(:member, :active, :owner)
        member = create(:member, :inactive, group: owner.group)
        sign_in_as(owner.user)

        patch group_member_roles_path(owner.group, member), params: { member: { roles: [ "administrator" ] } }

        expect(role_names(member)).to eq [ "administrator" ]
      end

      # WHY: #586 AC1, the group set up for an invitee before their Join.
      it "saves an invited member's roles, Owner included" do
        owner   = create(:member, :active, :owner)
        invited = create(:member, :invited, group: owner.group)
        sign_in_as(owner.user)

        patch group_member_roles_path(owner.group, invited), params: { member: { roles: %w[ owner ] } }

        expect(response).to redirect_to group_member_path(owner.group, invited)
        expect(role_names(invited)).to eq %w[ owner ]
      end
    end

    context "when signed in as an administrator" do
      # WHY: GHI-547 AC7, a request sent anyway.
      it "refuses to grant a role" do
        actor  = create(:member, :active, :administrator)
        member = create(:member, :active, group: actor.group)
        sign_in_as(actor.user)

        patch group_member_roles_path(actor.group, member), params: { member: { roles: [ "events_administrator" ] } }

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
        expect(member.reload.roles).to be_empty
      end

      # WHY: GHI-547 AC7, a request sent anyway.
      it "refuses to revoke a role" do
        actor  = create(:member, :active, :administrator)
        member = create(:member, :active, :events_administrator, group: actor.group)
        sign_in_as(actor.user)

        patch group_member_roles_path(actor.group, member), params: { member: { roles: [ "" ] } }

        expect(response).to redirect_to root_path
        expect(role_names(member)).to eq [ "events_administrator" ]
      end

      # WHY: #586 AC5, an invitee's roles still the owner's alone.
      it "refuses to grant an invited member a role" do
        actor   = create(:member, :active, :administrator)
        invited = create(:member, :invited, group: actor.group)
        sign_in_as(actor.user)

        patch group_member_roles_path(actor.group, invited), params: { member: { roles: [ "events_administrator" ] } }

        expect(response).to redirect_to root_path
        expect(invited.reload.roles).to be_empty
      end
    end

    context "when signed in as a members administrator" do
      # WHY: GHI-547 AC7, a request sent anyway.
      it "refuses to grant a role" do
        actor  = create(:member, :active, :members_administrator)
        member = create(:member, :active, group: actor.group)
        sign_in_as(actor.user)

        patch group_member_roles_path(actor.group, member), params: { member: { roles: [ "events_administrator" ] } }

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
        expect(member.reload.roles).to be_empty
      end

      # WHY: GHI-547 AC7, a request sent anyway.
      it "refuses to revoke a role" do
        actor  = create(:member, :active, :members_administrator)
        member = create(:member, :active, :events_administrator, group: actor.group)
        sign_in_as(actor.user)

        patch group_member_roles_path(actor.group, member), params: { member: { roles: [ "" ] } }

        expect(response).to redirect_to root_path
        expect(role_names(member)).to eq [ "events_administrator" ]
      end
    end

    context "when signed in as an events administrator" do
      # WHY: GHI-547 AC7, a request sent anyway.
      it "refuses to grant a role" do
        actor  = create(:member, :active, :events_administrator)
        member = create(:member, :active, group: actor.group)
        sign_in_as(actor.user)

        patch group_member_roles_path(actor.group, member), params: { member: { roles: [ "events_administrator" ] } }

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
        expect(member.reload.roles).to be_empty
      end

      # WHY: GHI-547 AC7, a request sent anyway.
      it "refuses to revoke a role" do
        actor  = create(:member, :active, :events_administrator)
        member = create(:member, :active, :events_administrator, group: actor.group)
        sign_in_as(actor.user)

        patch group_member_roles_path(actor.group, member), params: { member: { roles: [ "" ] } }

        expect(response).to redirect_to root_path
        expect(role_names(member)).to eq [ "events_administrator" ]
      end
    end

    context "when signed in as a member holding no role" do
      # WHY: GHI-547 AC7, a request sent anyway.
      it "refuses to grant a role" do
        actor  = create(:member, :active)
        member = create(:member, :active, group: actor.group)
        sign_in_as(actor.user)

        patch group_member_roles_path(actor.group, member), params: { member: { roles: [ "events_administrator" ] } }

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
        expect(member.reload.roles).to be_empty
      end

      # WHY: GHI-547 AC7, a request sent anyway.
      it "refuses to revoke a role" do
        actor  = create(:member, :active)
        member = create(:member, :active, :events_administrator, group: actor.group)
        sign_in_as(actor.user)

        patch group_member_roles_path(actor.group, member), params: { member: { roles: [ "" ] } }

        expect(response).to redirect_to root_path
        expect(role_names(member)).to eq [ "events_administrator" ]
      end
    end

    context "when signed in as a paused owner" do
      # WHY: GHI-547 AC7.
      it "refuses and changes nothing" do
        owner  = create(:member, :paused, :owner)
        create(:member, :active, :owner, group: owner.group)
        member = create(:member, :active, group: owner.group)
        sign_in_as(owner.user)

        patch group_member_roles_path(owner.group, member), params: { member: { roles: [ "administrator" ] } }

        expect(response).to redirect_to root_path
        expect(member.reload.roles).to be_empty
      end
    end

    context "when signed in as a member who may not see an invited member" do
      # WHY: GHI-547 AC7 and #586 AC5.
      it "returns 404 and changes nothing" do
        actor   = create(:member, :active, :events_administrator)
        invited = create(:member, :invited, group: actor.group)
        sign_in_as(actor.user)

        patch group_member_roles_path(actor.group, invited), params: { member: { roles: [ "administrator" ] } }

        expect(response).to have_http_status :not_found
        expect(invited.reload.roles).to be_empty
      end
    end
  end
end
