require "rails_helper"

RSpec.describe "Feedbacks", type: :request do
  describe "GET /feedbacks/new" do
    context "when signed in" do
      it "records the page the form was opened from, without its query string" do
        sign_in_as(create(:user))

        get new_feedback_path, headers: { "Referer" => "http://www.example.com/groups/3/events?token=secret" }
        page_field = Nokogiri::HTML(response.body).at_css("input[name='feedback[page]']")

        expect(page_field["value"]).to eq "/groups/3/events"
      end
    end

    context "when not signed in" do
      it "redirects to sign in" do
        get new_feedback_path

        expect(response).to redirect_to new_session_path(return_to: request.fullpath)
      end
    end
  end

  describe "POST /feedbacks" do
    context "when signed in" do
      it "saves the feedback with the request's user agent and shows the thank-you page" do
        user = create(:user)
        sign_in_as(user)

        post feedbacks_path, params: { feedback: { description: "The dock covers Save.", page: "/groups/3", viewport_width: "390", user_agent: "Forged/1.0" } },
          headers: { "User-Agent" => "TestPhone/1.0" }
        feedback = user.feedbacks.sole

        expect(response).to redirect_to feedback_path(feedback)
        expect(response).to have_http_status :see_other
        expect(flash[:notice]).to eq "Your feedback was sent."
        expect([ feedback.description, feedback.page, feedback.viewport_width, feedback.user_agent ]).to eq [ "The dock covers Save.", "/groups/3", "390", "TestPhone/1.0" ]
      end

      it "keeps a user agent of up to 3,000 characters and cuts a longer one there" do
        user = create(:user)
        sign_in_as(user)

        post feedbacks_path, params: { feedback: { description: "The dock covers Save." } }, headers: { "User-Agent" => "a" * 3_001 }

        expect(user.feedbacks.sole.user_agent).to eq "a" * 3_000
      end

      it "saves the picked screenshots with the feedback" do
        user = create(:user)
        sign_in_as(user)

        post feedbacks_path, params: { feedback: { description: "See the picture.", screenshots: [ fixture_file_upload("screenshot-1.png", "image/png") ] } }

        expect(user.feedbacks.sole.screenshots.map { it.filename.to_s }).to eq [ "screenshot-1.png" ]
      end

      it "files the saved feedback as an issue in the background" do
        sign_in_as(create(:user))

        expect { post feedbacks_path, params: { feedback: { description: "The dock covers Save." } } }
          .to have_enqueued_job(Feedback::FileIssueJob)
      end

      it "refuses a blank description and saves nothing" do
        sign_in_as(create(:user))

        expect { post feedbacks_path, params: { feedback: { description: "" } } }.not_to change(Feedback, :count)
        expect(response).to have_http_status :unprocessable_content
        expect(response.body).to include "Description can&#39;t be blank"
      end

      it "accepts five submissions within ten minutes and refuses the sixth" do
        user = create(:user)
        sign_in_as(user)

        5.times { post feedbacks_path, params: { feedback: { description: "Another thing." } } }
        post feedbacks_path, params: { feedback: { description: "One more thing.", page: "/groups/7/events" } }
        form = Nokogiri::HTML(response.body)

        expect(response).to have_http_status :too_many_requests
        expect(response.body).to include "You&#39;ve sent a lot of feedback just now. Please try again later."
        expect([ form.at_css("textarea").text.strip, form.at_css("input[name='feedback[page]']")["value"] ]).to eq [ "One more thing.", "/groups/7/events" ]
        expect(user.feedbacks.count).to eq 5
      end
    end

    context "when not signed in" do
      it "redirects to sign in and saves nothing" do
        expect { post feedbacks_path, params: { feedback: { description: "Hello" } } }.not_to change(Feedback, :count)
        expect(response).to redirect_to new_session_path
      end
    end
  end

  describe "GET /500.html" do
    it "links to the feedback form" do
      get "/500.html"

      expect(Nokogiri::HTML(response.body).css("a").map { it["href"] }).to eq [ new_feedback_path ]
    end
  end

  describe "GET /feedbacks/:id" do
    context "when signed in" do
      it "thanks the user and leads back to the page they came from" do
        feedback = create(:feedback, page: "/groups/3/events")
        sign_in_as(feedback.user)

        get feedback_path(feedback)
        back = Nokogiri::HTML(response.body).at_css("main a.btn-primary")

        expect(response.body).to include "Thank you"
        expect([ back.text.squish, back["href"] ]).to eq [ "Back to where you were", "/groups/3/events" ]
      end

      it "thanks the user on behalf of Chorifico on chorifico.com" do
        host! "chorifico.com"
        feedback = create(:feedback)
        sign_in_as(feedback.user)

        get feedback_path(feedback)

        expect(response.body).to include "it helps us fix and improve Chorifico."
      end

      it "thanks the user on behalf of Groupifico on a domain that carries no brand" do
        feedback = create(:feedback)
        sign_in_as(feedback.user)

        get feedback_path(feedback)

        expect(response.body).to include "it helps us fix and improve Groupifico."
      end

      it "draws the tabs of the group the feedback was sent from" do
        member = create(:member)
        feedback = create(:feedback, user: member.user, page: "/groups/#{member.group.id}/events")
        sign_in_as(member.user)

        get feedback_path(feedback)

        expect(Nokogiri::HTML(response.body).css("nav.dock a").map { it["href"] }).to eq [ group_path(member.group), group_events_path(member.group), group_members_path(member.group) ]
      end

      it "draws no tabs for a group the user does not belong to" do
        feedback = create(:feedback, page: "/groups/#{create(:group).id}/events")
        sign_in_as(feedback.user)

        get feedback_path(feedback)

        expect(Nokogiri::HTML(response.body).css("nav.dock")).to be_empty
      end

      it "draws no tabs when the feedback was sent from outside a group" do
        member = create(:member)
        feedback = create(:feedback, user: member.user, page: "/user/profile/edit")
        sign_in_as(member.user)

        get feedback_path(feedback)

        expect(Nokogiri::HTML(response.body).css("nav.dock")).to be_empty
      end

      it "answers not found for another user's feedback" do
        sign_in_as(create(:user))

        get feedback_path(create(:feedback))

        expect(response).to have_http_status :not_found
      end
    end

    context "when not signed in" do
      it "redirects to sign in" do
        get feedback_path(create(:feedback))

        expect(response).to redirect_to new_session_path(return_to: request.fullpath)
      end
    end
  end

  # WHY: #599 AC5, a missing record outside the join pages still answering with `public/404.html`, which the join pages' own page must not replace.
  describe "GET /feedbacks/:id for a missing record, rendered the way production does" do
    # WHY: the test environment answers a missing record with its debug page instead, so `public/404.html` is only reached with the detailed exceptions off, as `spec/requests/groups_spec.rb` does for the same reason; restored in an ensure so the suite passes in any order.
    around do |example|
      original = Rails.application.env_config.slice("action_dispatch.show_exceptions", "action_dispatch.show_detailed_exceptions")
      Rails.application.env_config["action_dispatch.show_exceptions"] = :all
      Rails.application.env_config["action_dispatch.show_detailed_exceptions"] = false

      example.run
    ensure
      Rails.application.env_config.merge!(original)
    end

    it "answers another user's feedback with the stock 404 page" do
      sign_in_as(create(:user))

      get feedback_path(create(:feedback))

      expect(response).to have_http_status :not_found
      expect(response.body).to eq Rails.public_path.join("404.html").read
    end
  end
end
