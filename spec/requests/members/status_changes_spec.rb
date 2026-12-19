require "rails_helper"

RSpec.describe "Members::StatusChanges", type: :request do
  def on(year, month, day) = travel_to(Time.zone.local(year, month, day, 12))

  def history(member) = member.status_changes.order(:starts_on).pluck(:starts_on, :status)

  # A member active from 2 Jan, paused from 1 Jun and active again from 14 Sep 2026, in the group of a members administrator, with today 28 Nov 2026.
  def three_periods(actor)
    on(2026, 1, 2)
    member = create(:member, :active, group: actor.group)
    on(2026, 11, 28)
    member.change_status(:paused, starts_on: Date.new(2026, 6, 1), updater: actor)
    member.change_status(:active, starts_on: Date.new(2026, 9, 14), updater: actor)
    member
  end

  def change_on(member, day) = member.status_changes.find_by!(starts_on: day)

  describe "GET /groups/:group_id/members/:member_id/status_changes/new" do
    context "when not signed in" do
      it "redirects to the sign-in page" do
        member = create(:member, :active)

        get new_group_member_status_change_path(member.group, member)

        expect(response).to redirect_to new_session_path(return_to: request.fullpath)
      end
    end

    context "when signed in as a members administrator" do
      it "draws the form adding a change to the member's history, with where its start date lands" do
        actor  = create(:member, :active, :members_administrator)
        member = three_periods(actor)
        sign_in_as actor.user

        get new_group_member_status_change_path(actor.group, member)

        html = Nokogiri::HTML(response.body)
        field = html.at_css("form[action='#{group_member_status_changes_path(actor.group, member)}'] input[name='member_status_change[starts_on]']")
        expect([ field["min"], field["max"] ]).to eq [ "2026-01-02", "2026-11-28" ]
        expect(html.at_css("#member_status_change_starts_on_hint").text).to eq "Between 2 Jan 2026 and today. From 14 Sep 2026 on it becomes #{member.full_name}'s current status; earlier, it takes its place between the changes around it."
      end

      # WHY: GHI-594 RF3; leaving the form goes back to the Status history tab it was opened from, not to the first tab the member page draws.
      it "points Back and Cancel at the member's Status history tab" do
        actor  = create(:member, :active, :members_administrator)
        member = create(:member, :active, group: actor.group)
        sign_in_as actor.user

        get new_group_member_status_change_path(actor.group, member)

        html = Nokogiri::HTML(response.body)
        expect([ html.at_css("a[aria-label='Back']")["href"], html.at_xpath("//a[normalize-space()='Cancel']")["href"] ]).to eq [ group_member_path(actor.group, member, tab: "status_history") ] * 2
      end

      # WHY: #586 AC3, the warning standing in for a refusal until #673.
      it "warns that an invited member who has never signed in has not verified their address" do
        actor   = create(:member, :active, :members_administrator)
        invitee = create(:member, :invited, group: actor.group, user: create(:user, first_signed_in_at: nil))
        sign_in_as actor.user

        get new_group_member_status_change_path(actor.group, invitee)

        expect(Nokogiri::HTML(response.body).css("main .alert-warning").map { it.text.squish }).to eq [ "#{invitee.full_name} has never signed in, so email address #{invitee.email} is not verified yet." ]
      end

      # WHY: #586 RF1; an invitee who never joined has nothing to leave.
      it "offers an invited member Active and Paused but not Inactive" do
        actor   = create(:member, :active, :members_administrator)
        invitee = create(:member, :invited, group: actor.group)
        sign_in_as actor.user

        get new_group_member_status_change_path(actor.group, invitee)

        expect(Nokogiri::HTML(response.body).css("main input[type=radio][name='member_status_change[status]']").map { it["value"] }).to eq %w[ active paused ]
      end

      # WHY: #586 AC4.
      it "draws no warning for an invited member who has signed in before" do
        actor   = create(:member, :active, :members_administrator)
        invitee = create(:member, :invited, group: actor.group, user: create(:user, first_signed_in_at: 1.day.ago))
        sign_in_as actor.user

        get new_group_member_status_change_path(actor.group, invitee)

        expect(Nokogiri::HTML(response.body).css("main .alert-warning")).to be_empty
      end

      # WHY: #586 AC4, a joined member who never signed in, as an imported one is.
      it "draws no warning for a joined member who has never signed in" do
        actor  = create(:member, :active, :members_administrator)
        member = create(:member, :active, group: actor.group, user: create(:user, first_signed_in_at: nil))
        sign_in_as actor.user

        get new_group_member_status_change_path(actor.group, member)

        expect(Nokogiri::HTML(response.body).css("main .alert-warning")).to be_empty
      end
    end

    # WHY: GHI-477 AC12.
    context "when signed in as a member who may not change a status" do
      it "refuses the form" do
        actor  = create(:member, :active, :events_administrator)
        member = create(:member, :active, group: actor.group)
        sign_in_as actor.user

        get new_group_member_status_change_path(actor.group, member)

        expect(response).to redirect_to root_path
      end
    end
  end

  describe "POST /groups/:group_id/members/:member_id/status_changes" do
    context "when not signed in" do
      it "redirects to the sign-in page and adds nothing" do
        member = create(:member, :active)

        expect { post group_member_status_changes_path(member.group, member), params: { member_status_change: { status: "paused", starts_on: "2026-11-01" } } }
          .not_to change(Member::StatusChange, :count)

        expect(response).to redirect_to new_session_path
      end
    end

    context "when signed in as a members administrator" do
      # WHY: GHI-477 AC3.
      it "adds a change with an earlier start date between its neighbours and returns to the member" do
        actor  = create(:member, :active, :members_administrator)
        member = three_periods(actor)
        sign_in_as actor.user

        post group_member_status_changes_path(actor.group, member), params: { member_status_change: { status: "inactive", starts_on: "2026-03-01" } }

        expect(response).to redirect_to group_member_path(actor.group, member, tab: "status_history")
        expect(history(member)).to eq [ [ Date.new(2026, 1, 2), "active" ], [ Date.new(2026, 3, 1), "inactive" ], [ Date.new(2026, 6, 1), "paused" ], [ Date.new(2026, 9, 14), "active" ] ]
      end

      # WHY: GHI-477 AC5.
      it "refuses a start date after today with a message on the field" do
        actor  = create(:member, :active, :members_administrator)
        member = three_periods(actor)
        sign_in_as actor.user

        post group_member_status_changes_path(actor.group, member), params: { member_status_change: { status: "paused", starts_on: "2026-11-29" } }

        expect(response).to have_http_status :unprocessable_content
        expect(Nokogiri::HTML(response.body).at_css("#member_status_change_starts_on_error").text).to eq "Start date cannot be after today"
      end

      # WHY: #586 AC2, the group set up for an invitee before their Join.
      it "moves an invited member to active and returns to the member" do
        actor   = create(:member, :active, :members_administrator)
        invitee = create(:member, :invited, group: actor.group)
        sign_in_as actor.user

        post group_member_status_changes_path(actor.group, invitee), params: { member_status_change: { status: "active", starts_on: Date.current.iso8601 } }

        expect(response).to redirect_to group_member_path(actor.group, invitee, tab: "status_history")
        expect(invitee.reload.status).to eq "active"
      end
    end

    # WHY: GHI-477 AC12.
    context "when signed in as a member who may not change a status" do
      # WHY: #586 AC5.
      it "answers a change sent for an invited member as a missing record, adding nothing" do
        actor   = create(:member, :active, :events_administrator)
        invitee = create(:member, :invited, group: actor.group)
        sign_in_as actor.user

        expect { post group_member_status_changes_path(actor.group, invitee), params: { member_status_change: { status: "active", starts_on: Date.current.iso8601 } } }
          .not_to change(Member::StatusChange, :count)

        expect([ response, invitee.reload.status ]).to match [ have_http_status(:not_found), "invited" ]
      end

      it "refuses a change sent anyway, adding nothing" do
        actor  = create(:member, :active)
        member = create(:member, :active, group: actor.group)
        sign_in_as actor.user

        expect { post group_member_status_changes_path(actor.group, member), params: { member_status_change: { status: "paused", starts_on: Date.current.iso8601 } } }
          .not_to change(Member::StatusChange, :count)

        expect([ response, member.reload.status ]).to match [ redirect_to(root_path), "active" ]
      end
    end
  end

  describe "GET /groups/:group_id/members/:member_id/status_changes/:id/edit" do
    context "when not signed in" do
      it "redirects to the sign-in page" do
        member = create(:member, :active)

        get edit_group_member_status_change_path(member.group, member, member.status_changes.sole)

        expect(response).to redirect_to new_session_path(return_to: request.fullpath)
      end
    end

    context "when signed in as a members administrator" do
      # WHY: #586 RF1.
      it "offers the invitation's own change Active and Paused but not Inactive" do
        actor   = create(:member, :active, :members_administrator)
        invitee = create(:member, :invited, group: actor.group)
        sign_in_as actor.user

        get edit_group_member_status_change_path(actor.group, invitee, invitee.status_changes.sole)

        expect(Nokogiri::HTML(response.body).css("main input[type=radio][name='member_status_change[status]']").map { it["value"] }).to eq %w[ invited active paused ]
      end

      # WHY: #586 RF3 and AC3, the invitation's own change being a third way out of invited.
      it "warns on the invitation's own change that an invitee who has never signed in has not verified their address" do
        actor   = create(:member, :active, :members_administrator)
        invitee = create(:member, :invited, group: actor.group, user: create(:user, first_signed_in_at: nil))
        sign_in_as actor.user

        get edit_group_member_status_change_path(actor.group, invitee, invitee.status_changes.sole)

        expect(Nokogiri::HTML(response.body).css("main .alert-warning").map { it.text.squish }).to eq [ "#{invitee.full_name} has never signed in, so email address #{invitee.email} is not verified yet." ]
      end

      # WHY: #586 AC4.
      it "draws no warning on the change of a joined member who has never signed in" do
        actor  = create(:member, :active, :members_administrator)
        member = create(:member, :active, group: actor.group, user: create(:user, first_signed_in_at: nil))
        sign_in_as actor.user

        get edit_group_member_status_change_path(actor.group, member, member.status_changes.sole)

        expect(Nokogiri::HTML(response.body).css("main .alert-warning")).to be_empty
      end

      it "draws the change's form with the bounds its start date keeps, and a Remove naming the periods that merge" do
        actor  = create(:member, :active, :members_administrator)
        member = three_periods(actor)
        sign_in_as actor.user

        get edit_group_member_status_change_path(actor.group, member, change_on(member, Date.new(2026, 6, 1)))

        html = Nokogiri::HTML(response.body)
        expect(html.at_css("#member_status_change_starts_on_hint").text).to eq "Between 3 Jan 2026 and 13 Sep 2026, so it stays between the changes around it."
        expect(html.at_css("dialog p[id$='_body']").text).to eq "The paused period goes, and the active periods either side of it join into one, active since 2 Jan 2026. This can't be undone."
      end

      # WHY: GHI-594 RF3.
      it "points Back and Cancel at the member's Status history tab" do
        actor  = create(:member, :active, :members_administrator)
        member = create(:member, :active, group: actor.group)
        sign_in_as actor.user

        get edit_group_member_status_change_path(actor.group, member, member.status_changes.sole)

        html = Nokogiri::HTML(response.body)
        expect([ html.at_css("a[aria-label='Back']")["href"], html.at_xpath("//a[normalize-space()='Cancel']")["href"] ]).to eq [ group_member_path(actor.group, member, tab: "status_history") ] * 2
      end

      it "names on the latest change's Remove the status the member goes back to and the places they lose" do
        actor  = create(:member, :active, :members_administrator)
        member = three_periods(actor)
        sign_in_as actor.user

        get edit_group_member_status_change_path(actor.group, member, change_on(member, Date.new(2026, 9, 14)))

        expect(Nokogiri::HTML(response.body).at_css("dialog p[id$='_body']").text).to eq "#{member.full_name} goes back to paused, as from 1 Jun 2026. Their spots on events that have not ended are taken off, and so are their unanswered ones on events since 1 Jun 2026 that are still open to answers. This can't be undone."
      end

      # WHY: GHI-477 AC7.
      it "offers no Remove for the member's only change" do
        actor  = create(:member, :active, :members_administrator)
        member = create(:member, :active, group: actor.group)
        sign_in_as actor.user

        get edit_group_member_status_change_path(actor.group, member, member.status_changes.sole)

        expect(Nokogiri::HTML(response.body).css("main button").map { it.text.strip }).to eq [ "Save change" ]
      end

      # WHY: paused straight from the invitation, since joining takes the invitation's change over and leaves nothing before it.
      it "offers no Remove for a paused invitee's latest change when the one before it is the invitation" do
        actor   = create(:member, :active, :members_administrator)
        invitee = create(:member, :invited, group: actor.group)
        travel 1.day
        invitee.change_status(:paused, updater: actor)
        sign_in_as actor.user

        get edit_group_member_status_change_path(actor.group, invitee, change_on(invitee, Date.current))

        expect(Nokogiri::HTML(response.body).css("main button").map { it.text.strip }).to eq [ "Save change" ]
      end
    end

    # WHY: GHI-477 AC12.
    context "when signed in as a member who may not change a status" do
      it "refuses the form" do
        actor  = create(:member, :active)
        member = create(:member, :active, group: actor.group)
        sign_in_as actor.user

        get edit_group_member_status_change_path(actor.group, member, member.status_changes.sole)

        expect(response).to redirect_to root_path
      end

      it "answers an invited member's change as a missing record" do
        actor   = create(:member, :active)
        invitee = create(:member, :invited, group: actor.group)
        sign_in_as actor.user

        get edit_group_member_status_change_path(actor.group, invitee, invitee.status_changes.sole)

        expect(response).to have_http_status :not_found
      end
    end
  end

  describe "PATCH /groups/:group_id/members/:member_id/status_changes/:id" do
    context "when not signed in" do
      it "redirects to the sign-in page and changes nothing" do
        member = create(:member, :active)
        change = member.status_changes.sole

        patch group_member_status_change_path(member.group, member, change), params: { member_status_change: { status: "paused", starts_on: change.starts_on.iso8601 } }

        expect([ response, change.reload.status ]).to match [ redirect_to(new_session_path), "active" ]
      end
    end

    context "when signed in as a members administrator" do
      # WHY: GHI-477 AC10.
      it "saves the edited change as written by the editing member and returns to the member" do
        actor  = create(:member, :active, :members_administrator)
        member = three_periods(actor)
        change = change_on(member, Date.new(2026, 6, 1))
        change.update!(updater: member)
        sign_in_as actor.user

        patch group_member_status_change_path(actor.group, member, change), params: { member_status_change: { status: "inactive", starts_on: "2026-06-02" } }

        expect(response).to redirect_to group_member_path(actor.group, member, tab: "status_history")
        expect(change.reload).to have_attributes(status: "inactive", starts_on: Date.new(2026, 6, 2), updater_id: actor.id)
      end

      # WHY: GHI-477 AC4.
      it "refuses a start date that is not strictly between the neighbours', naming both bounds" do
        actor  = create(:member, :active, :members_administrator)
        member = three_periods(actor)
        sign_in_as actor.user

        patch group_member_status_change_path(actor.group, member, change_on(member, Date.new(2026, 6, 1))), params: { member_status_change: { status: "paused", starts_on: "2026-09-20" } }

        expect(response).to have_http_status :unprocessable_content
        expect(Nokogiri::HTML(response.body).at_css("#member_status_change_starts_on_error").text).to eq "Start date must be between 3 Jan 2026 and 13 Sep 2026"
      end
    end

    # WHY: GHI-477 AC12.
    context "when signed in as a member who may not change a status" do
      it "refuses an edit sent anyway, changing nothing" do
        actor  = create(:member, :active, :events_administrator)
        member = create(:member, :active, group: actor.group)
        change = member.status_changes.sole
        sign_in_as actor.user

        patch group_member_status_change_path(actor.group, member, change), params: { member_status_change: { status: "paused", starts_on: change.starts_on.iso8601 } }

        expect([ response, change.reload.status, member.reload.status ]).to match [ redirect_to(root_path), "active", "active" ]
      end
    end

    # WHY: #586 AC2.
    context "when signed in as an owner editing an invited member's change" do
      it "moves the member out of invited" do
        actor   = create(:member, :active, :owner)
        invitee = create(:member, :invited, group: actor.group)
        change  = invitee.status_changes.sole
        sign_in_as actor.user

        patch group_member_status_change_path(actor.group, invitee, change), params: { member_status_change: { status: "active", starts_on: change.starts_on.iso8601 } }

        expect([ response, invitee.reload.status ]).to match [ redirect_to(group_member_path(actor.group, invitee, tab: "status_history")), "active" ]
      end
    end
  end

  describe "DELETE /groups/:group_id/members/:member_id/status_changes/:id" do
    context "when not signed in" do
      it "redirects to the sign-in page and removes nothing" do
        on(2026, 1, 2)
        member = create(:member, :active)
        on(2026, 11, 28)
        member.change_status(:paused, starts_on: Date.new(2026, 6, 1), updater: member)

        delete group_member_status_change_path(member.group, member, change_on(member, Date.new(2026, 6, 1)))

        expect([ response, member.status_changes.count ]).to match [ redirect_to(new_session_path), 2 ]
      end
    end

    context "when signed in as a members administrator" do
      # WHY: GHI-477 AC6.
      it "removes the change, merges the periods either side of it and returns to the member" do
        actor  = create(:member, :active, :members_administrator)
        member = three_periods(actor)
        sign_in_as actor.user

        delete group_member_status_change_path(actor.group, member, change_on(member, Date.new(2026, 6, 1)))

        expect(response).to redirect_to group_member_path(actor.group, member, tab: "status_history")
        expect(history(member)).to eq [ [ Date.new(2026, 1, 2), "active" ] ]
      end

      # WHY: GHI-477 AC7.
      it "refuses removing the member's only change with a message" do
        actor  = create(:member, :active, :members_administrator)
        member = create(:member, :active, group: actor.group)
        sign_in_as actor.user

        delete group_member_status_change_path(actor.group, member, member.status_changes.sole)

        expect([ response, flash[:alert], member.status_changes.count ]).to match [ redirect_to(group_member_path(actor.group, member, tab: "status_history")), "This is the member's only change, so it cannot be removed.", 1 ]
      end
    end

    # WHY: GHI-477 AC11.
    context "when removing the latest change would leave the group without an active owner" do
      it "refuses it with a message, changing nothing" do
        on(2026, 1, 2)
        owner    = create(:member, :active, :owner)
        co_owner = create(:member, :active, :owner, group: owner.group)
        on(2026, 11, 28)
        owner.change_status(:paused, starts_on: Date.new(2026, 6, 1), updater: owner)
        owner.change_status(:active, starts_on: Date.new(2026, 9, 14), updater: owner)
        co_owner.roles.sole.destroy!
        sign_in_as owner.user

        delete group_member_status_change_path(owner.group, owner, change_on(owner, Date.new(2026, 9, 14)))

        expect([ flash[:alert], owner.reload.status, owner.status_changes.count ]).to eq [ "Status cannot leave the group without an active owner", "active", 3 ]
      end
    end

    # WHY: GHI-477 AC12.
    context "when signed in as a member who may not change a status" do
      it "refuses a removal sent anyway, removing nothing" do
        actor  = create(:member, :active, :members_administrator)
        member = three_periods(actor)
        other  = create(:member, :active, group: actor.group)
        sign_in_as other.user

        delete group_member_status_change_path(actor.group, member, change_on(member, Date.new(2026, 6, 1)))

        expect([ response, member.status_changes.count ]).to match [ redirect_to(root_path), 3 ]
      end
    end
  end
end
