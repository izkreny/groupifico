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

    context "when signed in as a non-member" do
      it "returns 404" do
        member = create(:member, :active)
        sign_in_as(create(:user))

        get edit_group_member_roles_path(member.group, member)

        expect(response).to have_http_status :not_found
      end
    end

    context "when signed in as an owner" do
      # WHY: GHI-547 AC2.
      it "draws a form holding the member's roles and nothing else, saving to the roles" do
        owner  = create(:member, :active, :owner)
        member = create(:member, :active, :events_administrator, group: owner.group)
        sign_in_as(owner.user)

        get edit_group_member_roles_path(owner.group, member)

        form = Nokogiri::HTML(response.body).at_css("form[action='#{group_member_roles_path(owner.group, member)}']")
        fields = form.css("input:not([type=hidden]), select, textarea").map { it["name"] }.uniq
        expect(fields).to eq [ "member[roles][]" ]
        expect(form.css("input[name='member[roles][]'][type=checkbox]").map { it["value"] }).to eq [ "owner", "administrator", "events_administrator", "members_administrator" ]
        expect(form.css("input[name='member[roles][]'][checked]").map { it["value"] }).to eq [ "events_administrator" ]
      end

      it "describes each role box with what it grants, and names the narrower ones it implies" do
        owner = create(:member, :active, :owner)
        sign_in_as(owner.user)

        get edit_group_member_roles_path(owner.group, owner)

        html  = Nokogiri::HTML(response.body)
        hints = html.css("input[name='member[roles][]'][type=checkbox]").map { html.at_css("##{it["aria-describedby"]}").text }
        rows  = html.css("[data-role-implications-target=role]").map { JSON.parse(it["data-implies"]) }
        expect(hints).to eq [ "everything", "all modules", "events only", "members only" ]
        expect(rows).to eq [ %w[administrator events_administrator members_administrator], %w[events_administrator members_administrator], [], [] ]
      end

      # WHY: GHI-547 AC6.
      it "draws the form for a member who has left" do
        owner  = create(:member, :active, :owner)
        member = create(:member, :inactive, group: owner.group)
        sign_in_as(owner.user)

        get edit_group_member_roles_path(owner.group, member)

        expect(response).to have_http_status :ok
      end

      # WHY: GHI-547 AC6.
      it "refuses the form for an invited member" do
        owner   = create(:member, :active, :owner)
        invited = create(:member, :invited, group: owner.group)
        sign_in_as(owner.user)

        get edit_group_member_roles_path(owner.group, invited)

        expect(response).to redirect_to root_path
      end
    end

    context "when signed in as an administrator" do
      # WHY: GHI-547 AC6.
      it "refuses the form with an alert" do
        actor  = create(:member, :active, :administrator)
        member = create(:member, :active, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_member_roles_path(actor.group, member)

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
      end
    end

    context "when signed in as a members administrator" do
      # WHY: GHI-547 AC6.
      it "refuses the form with an alert" do
        actor  = create(:member, :active, :members_administrator)
        member = create(:member, :active, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_member_roles_path(actor.group, member)

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
      end
    end

    context "when signed in as an events administrator" do
      # WHY: GHI-547 AC6.
      it "refuses the form with an alert" do
        actor  = create(:member, :active, :events_administrator)
        member = create(:member, :active, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_member_roles_path(actor.group, member)

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
      end
    end

    context "when signed in as a member holding no role" do
      # WHY: GHI-547 AC6.
      it "refuses the form with an alert" do
        actor  = create(:member, :active)
        member = create(:member, :active, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_member_roles_path(actor.group, member)

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
      end
    end

    context "when signed in as a paused owner" do
      # WHY: GHI-547 AC6.
      it "refuses the form" do
        owner  = create(:member, :paused, :owner)
        create(:member, :active, :owner, group: owner.group)
        member = create(:member, :active, group: owner.group)
        sign_in_as(owner.user)

        get edit_group_member_roles_path(owner.group, member)

        expect(response).to redirect_to root_path
      end
    end

    context "when signed in as a member who may not see an invited member" do
      # WHY: GHI-547 AC6.
      it "returns 404, as for a member who does not exist" do
        actor   = create(:member, :active, :events_administrator)
        invited = create(:member, :invited, group: actor.group)
        sign_in_as(actor.user)

        get edit_group_member_roles_path(actor.group, invited)

        expect(response).to have_http_status :not_found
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
      # WHY: GHI-547 AC3.
      it "grants the roles ticked and revokes the ones left out, back on the member page" do
        owner  = create(:member, :active, :owner)
        member = create(:member, :active, :events_administrator, group: owner.group)
        sign_in_as(owner.user)

        patch group_member_roles_path(owner.group, member), params: { member: { roles: [ "", "administrator", "members_administrator" ] } }

        expect(response).to redirect_to group_member_path(owner.group, member)
        expect(flash[:notice]).to eq "Roles were successfully updated."
        expect(role_names(member)).to eq [ "administrator", "members_administrator" ]
      end

      # WHY: GHI-547 AC3.
      it "revokes every role when the form posts none" do
        owner  = create(:member, :active, :owner)
        member = create(:member, :active, :administrator, group: owner.group)
        sign_in_as(owner.user)

        patch group_member_roles_path(owner.group, member), params: { member: { roles: [ "" ] } }

        expect(response).to redirect_to group_member_path(owner.group, member)
        expect(member.reload.roles).to be_empty
      end

      # WHY: GHI-547 AC3.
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

      it "saves their own form posting the roles they already hold, as the group's only owner" do
        owner = create(:member, :active, :owner)
        sign_in_as(owner.user)

        patch group_member_roles_path(owner.group, owner), params: { member: { roles: [ "", "owner" ] } }

        expect(flash[:alert]).to be_nil
        expect(flash[:notice]).to eq "Roles were successfully updated."
      end

      # WHY: GHI-547 AC4.
      it "refuses to revoke the owner role from the group's last active owner, with a message" do
        owner = create(:member, :active, :owner)
        sign_in_as(owner.user)

        patch group_member_roles_path(owner.group, owner), params: { member: { roles: [ "" ] } }

        expect(response).to redirect_to group_member_path(owner.group, owner)
        expect(flash[:alert]).to eq "A group must always have an owner."
        expect(role_names(owner)).to eq [ "owner" ]
      end

      # WHY: GHI-547 AC4, a grant posted beside the refused revoke lands neither.
      it "changes nothing when a grant comes in the same save as revoking the last active owner" do
        owner = create(:member, :active, :owner)
        sign_in_as(owner.user)

        patch group_member_roles_path(owner.group, owner), params: { member: { roles: [ "", "administrator" ] } }

        expect(flash[:alert]).to eq "A group must always have an owner."
        expect(role_names(owner)).to eq [ "owner" ]
      end

      # WHY: GHI-547 AC6.
      it "changes the roles of a member who has left" do
        owner  = create(:member, :active, :owner)
        member = create(:member, :inactive, group: owner.group)
        sign_in_as(owner.user)

        patch group_member_roles_path(owner.group, member), params: { member: { roles: [ "administrator" ] } }

        expect(role_names(member)).to eq [ "administrator" ]
      end

      # WHY: GHI-547 AC6.
      it "refuses to change an invited member's roles" do
        owner   = create(:member, :active, :owner)
        invited = create(:member, :invited, group: owner.group)
        sign_in_as(owner.user)

        patch group_member_roles_path(owner.group, invited), params: { member: { roles: [ "administrator" ] } }

        expect(response).to redirect_to root_path
        expect(invited.reload.roles).to be_empty
      end
    end

    context "when signed in as an administrator" do
      # WHY: GHI-547 AC6, a request sent anyway.
      it "refuses to grant a role" do
        actor  = create(:member, :active, :administrator)
        member = create(:member, :active, group: actor.group)
        sign_in_as(actor.user)

        patch group_member_roles_path(actor.group, member), params: { member: { roles: [ "events_administrator" ] } }

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
        expect(member.reload.roles).to be_empty
      end

      # WHY: GHI-547 AC6, a request sent anyway.
      it "refuses to revoke a role" do
        actor  = create(:member, :active, :administrator)
        member = create(:member, :active, :events_administrator, group: actor.group)
        sign_in_as(actor.user)

        patch group_member_roles_path(actor.group, member), params: { member: { roles: [ "" ] } }

        expect(response).to redirect_to root_path
        expect(role_names(member)).to eq [ "events_administrator" ]
      end
    end

    context "when signed in as a members administrator" do
      # WHY: GHI-547 AC6, a request sent anyway.
      it "refuses to grant a role" do
        actor  = create(:member, :active, :members_administrator)
        member = create(:member, :active, group: actor.group)
        sign_in_as(actor.user)

        patch group_member_roles_path(actor.group, member), params: { member: { roles: [ "events_administrator" ] } }

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
        expect(member.reload.roles).to be_empty
      end

      # WHY: GHI-547 AC6, a request sent anyway.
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
      # WHY: GHI-547 AC6, a request sent anyway.
      it "refuses to grant a role" do
        actor  = create(:member, :active, :events_administrator)
        member = create(:member, :active, group: actor.group)
        sign_in_as(actor.user)

        patch group_member_roles_path(actor.group, member), params: { member: { roles: [ "events_administrator" ] } }

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
        expect(member.reload.roles).to be_empty
      end

      # WHY: GHI-547 AC6, a request sent anyway.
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
      # WHY: GHI-547 AC6, a request sent anyway.
      it "refuses to grant a role" do
        actor  = create(:member, :active)
        member = create(:member, :active, group: actor.group)
        sign_in_as(actor.user)

        patch group_member_roles_path(actor.group, member), params: { member: { roles: [ "events_administrator" ] } }

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
        expect(member.reload.roles).to be_empty
      end

      # WHY: GHI-547 AC6, a request sent anyway.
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
      # WHY: GHI-547 AC6.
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
      # WHY: GHI-547 AC6.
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
