require 'rails_helper'

RSpec.describe "Registrations", type: :request do
  describe "PATCH /groups/:group_id/events/:event_id/registrations/:id" do
    context "when not signed in" do
      it "redirects to the sign-in page" do
        registration = create(:registration)

        patch group_event_registration_path(registration.event.group, registration.event, registration), params: { registration: { answer: "yes" } }

        expect(response).to redirect_to new_session_path
      end
    end

    context "when signed in as a non-member" do
      it "returns 404 and leaves the registration unchanged" do
        registration = create(:registration, answer: "unanswered")
        sign_in_as(create(:user))

        patch group_event_registration_path(registration.event.group, registration.event, registration), params: { registration: { answer: "yes" } }

        expect(response).to have_http_status :not_found
        expect(registration.reload.answer).to eq "unanswered"
      end
    end

    context "when signed in as an events administrator" do
      it "updates the registration" do
        event = create(:event)
        registration = create(:registration, event:, member: create(:member, group: event.group))
        actor = create(:member, :active, :events_administrator, group: event.group)
        sign_in_as(actor.user)

        patch group_event_registration_path(event.group, event, registration), params: { registration: { answer: "yes" } }

        expect(response).to redirect_to group_event_path(event.group, event)
        expect(registration.reload.answer).to eq "yes"
      end

      # Back to the exact URL of the page it was pressed on, so Turbo takes it as a refresh and morphs; from another site, or with no page named, the event itself.
      it "returns to the page it was pressed on, query and all" do
        event = create(:event)
        registration = create(:registration, event:, member: create(:member, group: event.group))
        sign_in_as(create(:member, :active, :events_administrator, group: event.group).user)
        screen = group_events_url(event.group, scope: "past")

        patch group_event_registration_path(event.group, event, registration), params: { registration: { answer: "yes" } }, headers: { "Referer" => screen }

        expect(response.location).to eq screen
      end

      it "returns to another page it was pressed on" do
        event = create(:event)
        registration = create(:registration, event:, member: create(:member, group: event.group))
        sign_in_as(create(:member, :active, :events_administrator, group: event.group).user)

        patch group_event_registration_path(event.group, event, registration), params: { registration: { answer: "yes" } }, headers: { "Referer" => group_url(event.group) }

        expect(response.location).to eq group_url(event.group)
      end

      it "returns to the event when pressed from another site" do
        event = create(:event)
        registration = create(:registration, event:, member: create(:member, group: event.group))
        sign_in_as(create(:member, :active, :events_administrator, group: event.group).user)

        patch group_event_registration_path(event.group, event, registration), params: { registration: { answer: "yes" } }, headers: { "Referer" => "https://elsewhere.example#{group_event_path(event.group, event)}" }

        expect(response.location).to eq group_event_url(event.group, event)
      end

      # An answer is a button rather than a field, so a refused write has no form to return to:
      # the message lands on the screen the buttons live on.
      it "returns to the event with the message when the answer is invalid" do
        event = create(:event)
        registration = create(:registration, event:, member: create(:member, group: event.group))
        actor = create(:member, :active, :events_administrator, group: event.group)
        sign_in_as(actor.user)

        patch group_event_registration_path(event.group, event, registration), params: { registration: { answer: "bogus" } }

        expect(response).to redirect_to group_event_path(event.group, event)
        expect(flash[:alert]).to be_present
      end

      # member_id is not permitted on update at all, so an events administrator cannot hand a
      # registration on either. Correcting who a registration is for is deleting it and making
      # another, which the events table already decides.
      it "cannot move a registration onto another member" do
        event = create(:event)
        holder = create(:member, group: event.group)
        registration = create(:registration, event:, member: holder)
        other = create(:member, group: event.group)
        actor = create(:member, :active, :events_administrator, group: event.group)
        sign_in_as(actor.user)

        patch group_event_registration_path(event.group, event, registration), params: { registration: { member_id: other.id, answer: "yes" } }

        expect(registration.reload.member).to eq holder
      end

      it "lets a member change their own answer while holding no role" do
        event = create(:event)
        actor = create(:member, :active, group: event.group)
        registration = create(:registration, answer: "unanswered", event:, member: actor)
        sign_in_as(actor.user)

        patch group_event_registration_path(event.group, event, registration), params: { registration: { answer: "yes" } }

        expect(registration.reload.answer).to eq "yes"
      end

      # WHY: GHI-729 AC5.
      it "refuses a posted unanswered with a message" do
        event = create(:event, status: :confirmed)
        registration = create(:registration, answer: "yes", event:, member: create(:member, group: event.group))
        sign_in_as(create(:member, :active, :events_administrator, group: event.group).user)

        patch group_event_registration_path(event.group, event, registration), params: { registration: { answer: "unanswered" } }

        expect(response).to redirect_to group_event_path(event.group, event)
        expect(flash[:alert]).to eq "An answer can't be set to unanswered."
        expect(registration.reload.answer).to eq "yes"
      end

      it "refuses a member posting unanswered onto their own registration with a message" do
        event = create(:event, status: :confirmed)
        actor = create(:member, :active, group: event.group)
        registration = create(:registration, answer: "yes", event:, member: actor)
        sign_in_as(actor.user)

        patch group_event_registration_path(event.group, event, registration), params: { registration: { answer: "unanswered" } }

        expect(flash[:alert]).to eq "An answer can't be set to unanswered."
        expect(registration.reload.answer).to eq "yes"
      end

      it "refuses a posted unanswered with a message on a registration still unanswered" do
        event = create(:event, status: :confirmed)
        actor = create(:member, :active, group: event.group)
        registration = create(:registration, answer: "unanswered", event:, member: actor)
        sign_in_as(actor.user)

        patch group_event_registration_path(event.group, event, registration), params: { registration: { answer: "unanswered" } }

        expect(flash[:alert]).to eq "An answer can't be set to unanswered."
      end

      it "ignores a posted event_id, leaving the registration on its own event" do
        event = create(:event)
        registration = create(:registration, event:, member: create(:member, group: event.group))
        original_event = registration.event
        other_event = create(:event)
        actor = create(:member, :active, group: event.group)
        sign_in_as(actor.user)

        patch group_event_registration_path(event.group, event, registration), params: { registration: { event_id: other_event.id } }

        expect(registration.reload.event).to eq original_event
      end
    end

    context "when signed in as the event's manager" do
      # WHY: GHI-530 AC1. An answer the manager corrects on their own event.
      it "changes another member's answer" do
        manager = create(:member, :active)
        event = create(:event, group: manager.group, manager:)
        registration = create(:registration, answer: "yes", event:, member: create(:member, group: event.group))
        sign_in_as(manager.user)

        patch group_event_registration_path(event.group, event, registration), params: { registration: { answer: "no" } }

        expect(registration.reload.answer).to eq "no"
      end

      # WHY: GHI-729 AC5. Correcting an answer moves it between yes, maybe and no alone.
      it "refuses to put another member's answer back to unanswered, with a message" do
        manager = create(:member, :active)
        event = create(:event, group: manager.group, manager:)
        registration = create(:registration, answer: "yes", event:, member: create(:member, group: event.group))
        sign_in_as(manager.user)

        patch group_event_registration_path(event.group, event, registration), params: { registration: { answer: "unanswered" } }

        expect(flash[:alert]).to eq "An answer can't be set to unanswered."
        expect(registration.reload.answer).to eq "yes"
      end

      # WHY: GHI-530 AC3. Managing one event corrects nothing on another.
      it "refuses on an event they do not manage" do
        manager = create(:member, :active)
        create(:event, group: manager.group, manager:)
        event = create(:event, group: manager.group)
        registration = create(:registration, answer: "yes", event:, member: create(:member, group: event.group))
        sign_in_as(manager.user)

        patch group_event_registration_path(event.group, event, registration), params: { registration: { answer: "no" } }

        expect(response).to redirect_to root_path
        expect(registration.reload.answer).to eq "yes"
      end

      # WHY: GHI-530 AC4. A paused manager keeps read and loses every write.
      it "refuses while paused" do
        manager = create(:member, :paused)
        event = create(:event, group: manager.group, manager:)
        registration = create(:registration, answer: "yes", event:, member: create(:member, group: event.group))
        sign_in_as(manager.user)

        patch group_event_registration_path(event.group, event, registration), params: { registration: { answer: "no" } }

        expect(response).to redirect_to root_path
        expect(registration.reload.answer).to eq "yes"
      end
    end

    context "when signed in as a paused member" do
      it "refuses with a redirect carrying an alert, and leaves the registration unchanged" do
        event = create(:event)
        registration = create(:registration, event:, member: create(:member, group: event.group), answer: "unanswered")
        actor = create(:member, :paused, group: event.group)
        sign_in_as(actor.user)

        patch group_event_registration_path(event.group, event, registration), params: { registration: { answer: "yes" } }

        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
        expect(registration.reload.answer).to eq "unanswered"
      end
    end

    # update? is decided against the record as loaded, so a member passes it on their own
    # registration before any posted member_id is applied. Permitting member_id there let them
    # answer for somebody else and lose their own registration in the same request - two capabilities
    # the events table gives the three roles and the event's manager, and one it gives nobody.
    context "when a member posts another member's id onto their own registration" do
      it "leaves the registration where it was, and answers for nobody else" do
        event = create(:event)
        actor = create(:member, :active, group: event.group)
        other = create(:member, group: event.group)
        registration = create(:registration, answer: "unanswered", event:, member: actor)
        sign_in_as(actor.user)

        patch group_event_registration_path(event.group, event, registration),
          params: { registration: { member_id: other.id, answer: "yes" } }

        expect(registration.reload.member).to eq actor
        expect(other.registrations).to be_empty
      end
    end
  end
end
