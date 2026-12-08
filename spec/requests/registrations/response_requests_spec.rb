require 'rails_helper'

RSpec.describe "Registrations::ResponseRequests", type: :request do
  describe "POST /groups/:group_id/events/:event_id/registrations/:registration_id/response_request" do
    context "when not signed in" do
      it "redirects to the sign-in page" do
        registration = create(:registration)

        post group_event_registration_response_request_path(registration.event.group, registration.event, registration)

        expect(response).to redirect_to new_session_path
      end
    end

    context "when signed in as a non-member" do
      it "returns 404" do
        registration = create(:registration)
        sign_in_as(create(:user))

        post group_event_registration_response_request_path(registration.event.group, registration.event, registration)

        expect(response).to have_http_status :not_found
      end
    end

    context "when the registration belongs to another group's event" do
      it "returns 404 rather than reaching it through this group" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group, creator: actor)
        elsewhere = create(:registration, status: :reserved)
        sign_in_as(actor.user)

        post group_event_registration_response_request_path(event.group, event, elsewhere)

        expect(response).to have_http_status :not_found
        expect(elsewhere.reload).to be_reserved
      end
    end

    context "when signed in as a member holding no role" do
      it "refuses and leaves the held place as it was" do
        member = create(:member, :active)
        event = create(:event, group: member.group, creator: member)
        held = create(:registration, event:, member:, status: :reserved)
        sign_in_as(member.user)

        post group_event_registration_response_request_path(event.group, event, held)

        expect(held.reload).to be_reserved
        expect(response).to redirect_to root_path
      end

      it "emails nobody" do
        member = create(:member, :active)
        event = create(:event, group: member.group, creator: member)
        held = create(:registration, event:, member:, status: :reserved)
        sign_in_as(member.user)

        expect { post group_event_registration_response_request_path(event.group, event, held) }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
      end
    end

    context "when signed in as a paused events administrator" do
      it "refuses and leaves the held place as it was" do
        actor = create(:member, :paused, :events_administrator)
        event = create(:event, group: actor.group, creator: actor)
        held = create(:registration, event:, member: actor, status: :reserved)
        sign_in_as(actor.user)

        post group_event_registration_response_request_path(event.group, event, held)

        expect(held.reload).to be_reserved
        expect(response).to redirect_to root_path
      end
    end

    context "when signed in as the event's manager" do
      it "moves a held place to response_requested" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, creator: actor, manager: actor)
        held = create(:registration, event:, member: create(:member, group: event.group), status: :reserved)
        sign_in_as(actor.user)

        post group_event_registration_response_request_path(event.group, event, held)

        expect(held.reload).to be_response_requested
        expect(response).to redirect_to group_event_path(event.group, event)
      end

      # WHY: #452 AC2, a refusal the row's state answered is information, not a failure.
      it "refuses to request a response from a paused member as information, and leaves their held place as it was" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, creator: actor, manager: actor)
        held = create(:registration, event:, member: create(:member, :paused, group: event.group), status: :reserved)
        sign_in_as(actor.user)

        post group_event_registration_response_request_path(event.group, event, held)

        expect(held.reload).to be_reserved
        expect(response).to redirect_to group_event_path(event.group, event)
        expect(flash[:info]).to eq "#{held.member.full_name} is paused, so no response was requested."
      end

      # WHY: #452 AC2.
      it "refuses to request a response from an inactive member as information" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, creator: actor, manager: actor)
        held = create(:registration, event:, member: create(:member, :inactive, group: event.group), status: :reserved)
        sign_in_as(actor.user)

        post group_event_registration_response_request_path(event.group, event, held)

        expect(flash[:info]).to eq "#{held.member.full_name} is inactive, so no response was requested."
      end

      # WHY: #452 AC2.
      it "refuses on a concluded event as information, and leaves the held place as it was" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, creator: actor, manager: actor, status: :concluded)
        held = create(:registration, event:, member: create(:member, :active, group: event.group), status: :reserved)
        sign_in_as(actor.user)

        post group_event_registration_response_request_path(event.group, event, held)

        expect(held.reload).to be_reserved
        expect(flash[:info]).to eq "This event is concluded, so no response was requested."
      end

      # WHY: #452 AC2.
      it "refuses on a canceled event as information" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, creator: actor, manager: actor, status: :canceled)
        held = create(:registration, event:, member: create(:member, :active, group: event.group), status: :reserved)
        sign_in_as(actor.user)

        post group_event_registration_response_request_path(event.group, event, held)

        expect(flash[:info]).to eq "This event is canceled, so no response was requested."
      end

      it "leaves an answer as it was, because a request moves only a held place" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, creator: actor, manager: actor, status: :confirmed)
        answered = create(:registration, event:, member: create(:member, group: event.group), status: :no)
        sign_in_as(actor.user)

        post group_event_registration_response_request_path(event.group, event, answered)

        expect(answered.reload).to be_no
      end

      # The roster draws no plane on an answered row, so a press here comes from a page drawn before the member answered. WHY: #452 AC1, the answer is information, not a failure.
      it "says as information why nothing was requested of a member who has already answered" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, creator: actor, manager: actor, status: :confirmed)
        answered = create(:registration, event:, member: create(:member, :active, group: event.group), status: :no)
        sign_in_as(actor.user)

        post group_event_registration_response_request_path(event.group, event, answered)

        expect(flash[:info]).to eq "#{answered.member.full_name} has already answered, so no response was requested."
        expect(flash[:alert]).to be_nil
      end

      # WHY: #431 AC2, the tinted plane's Send again posts here, and asking again is what a press on a requested row does.
      it "asks a member who has a question waiting again, and keeps their row requested" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, creator: actor, manager: actor)
        requested = create(:registration, event:, member: create(:member, :active, group: event.group), status: :response_requested)
        sign_in_as(actor.user)

        expect { post group_event_registration_response_request_path(event.group, event, requested) }.to have_enqueued_mail(RegistrationMailer, :response_requested)

        expect(requested.reload).to be_response_requested
        expect(flash[:notice]).to eq "#{requested.member.full_name}'s response was requested again."
      end

      # WHY: GHI-642 AC6. The request without email leaves the row requested like any other, so Send again on it emails.
      it "emails the member on Send again after a request made without email" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, creator: actor, manager: actor)
        held = create(:registration, event:, member: create(:member, :active, group: event.group), status: :reserved)
        sign_in_as(actor.user)
        post group_event_response_request_path(event.group, event), params: { email: "0" }

        expect { post group_event_registration_response_request_path(event.group, event, held) }.to have_enqueued_mail(RegistrationMailer, :response_requested).once
      end
    end

    context "when signed in as an events administrator who does not manage the event" do
      # WHY: GHI-602 AC1.
      it "names the member who pressed the row, not the event's manager, in the email it sends" do
        actor = create(:member, :active, :events_administrator, user: create(:user, :with_full_profile, first_name: "Carla", last_name: "Duke"))
        event = create(:event, group: actor.group, manager: create(:member, :active, group: actor.group))
        held = create(:registration, event:, member: create(:member, :active, group: event.group), status: :reserved)
        sign_in_as(actor.user)

        expect { post group_event_registration_response_request_path(event.group, event, held) }.to have_enqueued_job(ActionMailer::MailDeliveryJob).with("RegistrationMailer", "response_requested", "deliver_now", params: { asker_name: "Carla Duke" }, args: [ held ]).once
      end

      # WHY: GHI-602 AC2.
      it "names the member who pressed Send again, not the event's manager, in the email it sends" do
        actor = create(:member, :active, :events_administrator, user: create(:user, :with_full_profile, first_name: "Carla", last_name: "Duke"))
        event = create(:event, group: actor.group, manager: create(:member, :active, group: actor.group))
        requested = create(:registration, event:, member: create(:member, :active, group: event.group), status: :response_requested)
        sign_in_as(actor.user)

        expect { post group_event_registration_response_request_path(event.group, event, requested) }.to have_enqueued_job(ActionMailer::MailDeliveryJob).with("RegistrationMailer", "response_requested", "deliver_now", params: { asker_name: "Carla Duke" }, args: [ requested ]).once
      end
    end
  end
end
