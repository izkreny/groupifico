require 'rails_helper'

RSpec.describe "Events::ResponseRequests", type: :request do
  describe "POST /groups/:group_id/events/:event_id/response_request" do
    context "when not signed in" do
      it "redirects to the sign-in page" do
        event = create(:event)

        post group_event_response_request_path(event.group, event)

        expect(response).to redirect_to new_session_path
      end
    end

    context "when signed in as a non-member" do
      it "returns 404 and requests nothing" do
        event = create(:event)
        sign_in_as(create(:user))

        expect { post group_event_response_request_path(event.group, event) }.not_to change(Registration, :count)
        expect(response).to have_http_status :not_found
      end
    end

    context "when signed in as a member holding no role" do
      it "refuses with a redirect carrying an alert, and requests nothing" do
        event = create(:event)
        member = create(:member, :active, group: event.group)
        sign_in_as(member.user)

        expect { post group_event_response_request_path(event.group, event) }.not_to change(Registration, :count)
        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
      end

      it "emails nobody" do
        event = create(:event)
        member = create(:member, :active, group: event.group)
        create(:registration, event:, member:, answer: :unanswered)
        sign_in_as(member.user)

        expect { post group_event_response_request_path(event.group, event), params: { email: "1" } }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
      end
    end

    context "when signed in as a members administrator" do
      it "refuses, because the registering row does not mark that column" do
        event = create(:event)
        actor = create(:member, :active, :members_administrator, group: event.group)
        sign_in_as(actor.user)

        expect { post group_event_response_request_path(event.group, event) }.not_to change(Registration, :count)
        expect(response).to redirect_to root_path
      end
    end

    context "when signed in as a paused events administrator" do
      it "refuses, because requesting is a write" do
        event = create(:event)
        actor = create(:member, :paused, :events_administrator, group: event.group)
        sign_in_as(actor.user)

        expect { post group_event_response_request_path(event.group, event) }.not_to change(Registration, :count)
        expect(response).to redirect_to root_path
      end
    end

    context "when signed in as the event's manager" do
      it "requests a response from every active member never asked" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, creator: actor, manager: actor)
        create(:registration, event:, member: actor, answer: :unanswered)
        create(:registration, event:, member: create(:member, :active, group: event.group), answer: :unanswered)
        sign_in_as(actor.user)

        post group_event_response_request_path(event.group, event), params: { email: "1" }

        expect(event.registrations.where.not(answer_requested_at: nil).count).to eq 2
        expect(response).to redirect_to group_event_path(event.group, event)
        expect(flash[:notice]).to eq "2 responses requested."
      end

      it "emails each member asked with the switch on" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, creator: actor, manager: actor)
        create(:registration, event:, member: actor, answer: :unanswered)
        create(:registration, event:, member: create(:member, :active, group: event.group), answer: :unanswered)
        sign_in_as(actor.user)

        expect { post group_event_response_request_path(event.group, event), params: { email: "1" } }.to have_enqueued_mail(RegistrationMailer, :response_requested).twice
      end

      # WHY: GHI-642 AC3. The same two members are asked as with email, and nobody is emailed.
      it "requests the same responses and emails nobody with the switch off" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, creator: actor, manager: actor)
        create(:registration, event:, member: actor, answer: :unanswered)
        create(:registration, event:, member: create(:member, :active, group: event.group), answer: :unanswered)
        sign_in_as(actor.user)

        expect { post group_event_response_request_path(event.group, event) }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)
        expect(event.registrations.where.not(answer_requested_at: nil).count).to eq 2
      end

      # WHY: GHI-642 AC5. The alert says how many were asked and that nobody was emailed, and offers the To do tab's address to copy beside its Dismiss.
      it "lands on an info alert offering the To do link after a request with the switch off" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, creator: actor, manager: actor)
        create(:registration, event:, member: actor, answer: :unanswered)
        sign_in_as(actor.user)

        post group_event_response_request_path(event.group, event)
        follow_redirect!

        alert = Nokogiri::HTML(response.body).at_css("#to_do")
        expect(alert.text.squish).to include "1 response requested. Nobody was emailed, so share the To do link instead.", "Copy the To do link"
        expect(alert.at_css("[data-clipboard-content-value]")["data-clipboard-content-value"]).to eq "http://www.example.com/groups/#{event.group.id}/events?scope=to_do"
        expect(alert.at_css("button[aria-label='Dismiss']")).to be_present
      end

      # WHY: PR #644's RF6. The copy button swaps its label and writes "Link copied" into its own status, so the alert around it is no live region, or a reader would announce the whole alert again on every copy, as the app's other copy buttons sit outside one.
      it "leaves the copy button's own status the only live region in the To do alert" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, creator: actor, manager: actor)
        create(:registration, event:, member: actor, answer: :unanswered)
        sign_in_as(actor.user)

        post group_event_response_request_path(event.group, event)
        follow_redirect!

        alert = Nokogiri::HTML(response.body).at_css("#to_do")
        expect(alert["role"]).to be_nil
        expect(alert.css("[role=status]").size).to eq 1
      end

      it "says nobody was left, offering no link, when the switch is off and nobody is left to ask" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, creator: actor, manager: actor)
        create(:registration, event:, member: actor, answer: :yes)
        sign_in_as(actor.user)

        post group_event_response_request_path(event.group, event)

        expect([ flash[:notice], flash[:info], flash[:to_do] ]).to eq [ "Nobody was left to request a response from.", nil, nil ]
      end

      # The styleguide draws the live roster, so pressing the button there lands back there rather than on the event.
      it "returns to the page it was pressed on" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, creator: actor, manager: actor)
        create(:registration, event:, member: actor, answer: :unanswered)
        sign_in_as(actor.user)

        post group_event_response_request_path(event.group, event), headers: { "HTTP_REFERER" => styleguide_url }

        expect(response).to redirect_to styleguide_url
      end
    end

    context "when signed in as an events administrator" do
      # Upcoming, because an event that has ended takes no `maybe` and the factory's date is random.
      it "requests a response from a member never asked, leaves an answer as it was, and leaves a member off the list off it" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group, creator: actor, status: :confirmed, starts_at: 1.day.from_now)
        unasked = create(:registration, event:, member: actor, answer: :unanswered)
        answered = create(:registration, event:, member: create(:member, :active, group: event.group), answer: :maybe)
        off_the_list = create(:member, :active, group: event.group)
        sign_in_as(actor.user)

        post group_event_response_request_path(event.group, event), params: { email: "1" }

        expect([ unasked, answered ].map { it.reload.slice(:answer, :answer_requested_at).values }).to match [ [ "unanswered", be_present ], [ "maybe", nil ] ]
        expect(event.registrations.where(member: off_the_list)).to be_empty
        expect(flash[:notice]).to eq "1 response requested."
      end

      it "says so when nobody was left to request a response from" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group, creator: actor)
        create(:registration, event:, member: actor, answer: :yes)
        sign_in_as(actor.user)

        post group_event_response_request_path(event.group, event)

        expect(flash[:notice]).to eq "Nobody was left to request a response from."
      end

      # WHY: GHI-602 AC1.
      it "names the member who pressed Request all, not the event's manager, in the email it sends" do
        actor = create(:member, :active, :events_administrator, user: create(:user, :with_full_profile, first_name: "Carla", last_name: "Duke"))
        event = create(:event, group: actor.group, manager: create(:member, :active, group: actor.group))
        unasked = create(:registration, event:, member: create(:member, :active, group: event.group), answer: :unanswered)
        sign_in_as(actor.user)

        expect { post group_event_response_request_path(event.group, event), params: { email: "1" } }.to have_enqueued_job(ActionMailer::MailDeliveryJob).with("RegistrationMailer", "response_requested", "deliver_now", params: { asker_name: "Carla Duke" }, args: [ unasked ]).once
      end
    end
  end
end
