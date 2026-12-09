require 'rails_helper'

RSpec.describe "Events::ListFillings", type: :request do
  describe "POST /groups/:group_id/events/:event_id/list_filling" do
    context "when not signed in" do
      it "redirects to the sign-in page" do
        event = create(:event)

        post group_event_list_filling_path(event.group, event)

        expect(response).to redirect_to new_session_path
      end
    end

    context "when signed in as a non-member" do
      it "returns 404 and reserves nothing" do
        event = create(:event)
        sign_in_as(create(:user))

        expect { post group_event_list_filling_path(event.group, event) }.not_to change(Registration, :count)
        expect(response).to have_http_status :not_found
      end
    end

    context "when signed in as a member holding no role" do
      # WHY: GHI-604 AC3.
      it "refuses with a redirect carrying an alert, reserves nothing and emails nobody" do
        event = create(:event)
        member = create(:member, :active, group: event.group)
        sign_in_as(member.user)

        expect { post group_event_list_filling_path(event.group, event) }.not_to change(Registration, :count)
        expect(response).to redirect_to root_path
        expect(flash[:alert]).to be_present
        expect(enqueued_jobs).to be_empty
      end
    end

    context "when signed in as a members administrator" do
      it "refuses, because the registering row does not mark that column" do
        event = create(:event)
        actor = create(:member, :active, :members_administrator, group: event.group)
        sign_in_as(actor.user)

        expect { post group_event_list_filling_path(event.group, event) }.not_to change(Registration, :count)
        expect(response).to redirect_to root_path
      end
    end

    context "when signed in as a paused events administrator" do
      it "refuses, because filling the list is a write" do
        event = create(:event)
        actor = create(:member, :paused, :events_administrator, group: event.group)
        sign_in_as(actor.user)

        expect { post group_event_list_filling_path(event.group, event) }.not_to change(Registration, :count)
        expect(response).to redirect_to root_path
      end
    end

    context "when signed in as the event's manager" do
      # WHY: GHI-604 AC2. A paused member gets neither a place nor a request.
      it "reserves a place for every active member, requests each response and lands on the event saying how many" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, creator: actor, manager: actor)
        create_list(:member, 2, :active, group: event.group)
        create(:member, :paused, group: event.group)
        sign_in_as(actor.user)

        expect { post group_event_list_filling_path(event.group, event), params: { email: "1" } }.to have_enqueued_mail(RegistrationMailer, :response_requested).exactly(3).times

        expect(event.registrations.pluck(:status)).to eq %w[ response_requested response_requested response_requested ]
        expect(response).to redirect_to group_event_path(event.group, event)
        expect(flash[:notice]).to eq "3 responses requested."
      end

      # WHY: GHI-642 AC3 and AC5. The same three members get a place and a request as with email, nobody is emailed, and the alert offers the To do link.
      it "reserves and requests the same members, emails nobody and offers the To do link with the switch off" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, creator: actor, manager: actor)
        create_list(:member, 2, :active, group: event.group)
        create(:member, :paused, group: event.group)
        sign_in_as(actor.user)

        expect { post group_event_list_filling_path(event.group, event) }.not_to have_enqueued_mail(RegistrationMailer, :response_requested)

        expect(event.registrations.pluck(:status)).to eq %w[ response_requested response_requested response_requested ]
        expect(response).to redirect_to group_event_path(event.group, event)
        expect(flash[:to_do]).to eq("lead" => "3 responses requested.", "text" => "Nobody was emailed, so share the To do link instead.", "to_do_url" => "http://www.example.com/groups/#{event.group.id}/events?scope=to_do")
      end

      # WHY: GHI-604 AC4. The first request fails after every place is held, and the places go with it; the mail waits for a commit that never comes.
      it "holds no place and emails nobody when requesting fails after the reservations" do
        actor = create(:member, :active)
        event = create(:event, group: actor.group, creator: actor, manager: actor)
        create(:member, :active, group: event.group)
        sign_in_as(actor.user)

        expect {
          failing_on_request { post group_event_list_filling_path(event.group, event), params: { email: "1" } }
        }.not_to change(Registration, :count)
        expect(enqueued_jobs).to be_empty
      end
    end

    context "when signed in as an events administrator" do
      # The roster no longer offers it once anybody is listed, so this is a page drawn before the list changed.
      it "says so when nobody was left to request a response from" do
        actor = create(:member, :active, :events_administrator)
        event = create(:event, group: actor.group, creator: actor)
        create(:registration, event:, member: actor, status: :yes)
        sign_in_as(actor.user)

        post group_event_list_filling_path(event.group, event)

        expect(flash[:notice]).to eq "Nobody was left to request a response from."
      end

      # WHY: GHI-602 AC1.
      it "names the member who pressed Request all on the empty roster, not the event's manager, in every email it sends" do
        actor = create(:member, :active, :events_administrator, user: create(:user, :with_full_profile, first_name: "Carla", last_name: "Duke"))
        event = create(:event, group: actor.group, manager: create(:member, :active, group: actor.group))
        sign_in_as(actor.user)

        expect { post group_event_list_filling_path(event.group, event), params: { email: "1" } }.to have_enqueued_job(ActionMailer::MailDeliveryJob).with("RegistrationMailer", "response_requested", "deliver_now", params: { asker_name: "Carla Duke" }, args: [ instance_of(Registration) ]).exactly(3).times
      end
    end
  end

  # WHY: a callback set for one request, as `racing_on` in `spec/requests/events_spec.rb` sets one, because only the persistence layer can fail a request that `Registration#request_response` itself would make.
  def failing_on_request
    refuse = ->(registration) { raise ActiveRecord::RecordNotSaved, "refused" if registration.response_requested? }

    Registration.set_callback(:update, :before, refuse)
    yield
  ensure
    Registration.skip_callback(:update, :before, refuse)
  end
end
