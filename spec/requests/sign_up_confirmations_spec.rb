require 'rails_helper'

RSpec.describe "SignUpConfirmations", type: :request do
  describe "GET /sign_up_confirmation" do
    context "when not signed in" do
      # A mail filter opens every link in a message before the recipient does, so this GET is as
      # likely to be a scanner as a person. Both halves matter: it renders, and it creates nothing.
      it "renders the confirmation page and creates nothing" do
        token = SignUp.mint(email: "starter@example.com", group_name: "Chamber Choir")

        get sign_up_confirmation_path(token: token)

        expect(response).to have_http_status :ok
        expect(User.where(email: "starter@example.com")).not_to exist
        expect(Group.where(name: "Chamber Choir")).not_to exist
      end

      it "leaves the link unspent, so the button still works afterwards" do
        token = SignUp.mint(email: "starter@example.com", group_name: "Chamber Choir")

        get sign_up_confirmation_path(token: token)

        expect(SignUp.redeem!(token).group.name).to eq("Chamber Choir")
      end

      # Parsed out of the rendered HTML rather than matched as a string, so a frontend rewrite
      # cannot drop either value silently. Naming both is what stops a link nobody sent you being
      # indistinguishable from your own.
      it "names both the address and the group it would create" do
        get sign_up_confirmation_path(token: SignUp.mint(email: "starter@example.com", group_name: "Chamber Choir"))

        expect(page_text(response.body)).to include("starter@example.com").and include("Chamber Choir")
      end

      it "refuses a request carrying no token at all" do
        get sign_up_confirmation_path

        expect(response).to redirect_to new_sign_up_path
        expect(flash[:alert]).to eq "That confirmation link is invalid or has expired. Ask for a new one."
      end

      it "refuses a token that resolves to nothing" do
        get sign_up_confirmation_path(token: "not-a-real-token")

        expect(response).to redirect_to new_sign_up_path
        expect(flash[:alert]).to eq(SignUpConfirmationsController::INVALID_LINK)
      end

      # One browser can hold an outstanding sign-in link and an outstanding sign-up link at once,
      # and the two must not overwrite each other's place in the session.
      it "holds its token separately from an outstanding sign-in link" do
        user = create(:user, email: "member@example.com")
        get sign_in_path(token: SignInToken.mint(user))

        get sign_up_confirmation_path(token: SignUp.mint(email: "starter@example.com", group_name: "Chamber Choir"))

        expect(session[:sign_in_token]).to be_present
        expect(session[:sign_up]).to be_present
      end
    end

    context "when already signed in" do
      it "redirects to the root page rather than offering a second account" do
        sign_in_as(create(:user))

        get sign_up_confirmation_path(token: SignUp.mint(email: "starter@example.com", group_name: "Chamber Choir"))

        expect(response).to redirect_to root_path
      end
    end
  end

  describe "POST /sign_up_confirmation" do
    context "when not signed in" do
      it "creates the user, the group and the owner membership, and signs them in" do
        token = SignUp.mint(email: "starter@example.com", group_name: "Chamber Choir")
        get sign_up_confirmation_path(token: token)

        expect { post sign_up_confirmation_path }.to change(Session, :count).by(1)

        expect(response).to redirect_to group_url(Group.find_by!(name: "Chamber Choir"))
      end

      # The owner membership is what makes the landing page reachable at all: without it
      # `GroupPolicy` answers the redirect with a 404, so following it proves the membership as
      # well as the redirect target. The profile is set up in between, because a founder signs up
      # with an address alone and `ProfileSetup` sends them to the profile form before anything else.
      it "lands the new owner on a group page they are allowed to see" do
        get sign_up_confirmation_path(token: SignUp.mint(email: "starter@example.com", group_name: "Chamber Choir"))
        post sign_up_confirmation_path
        User.find_by!(email: "starter@example.com").profile.update!(first_name: "Ada", last_name: "Lovelace", mobile_phone: "+385911111111")

        follow_redirect!

        expect(response).to have_http_status :ok
      end

      # Signed out in between, because a second attempt while still signed in is refused by the
      # already-authenticated guard instead. The refusal lands on the second GET: a spent link
      # resolves to nothing, so the page carrying the button is never rendered again.
      it "refuses a second use of one link" do
        token = SignUp.mint(email: "starter@example.com", group_name: "Chamber Choir")
        get sign_up_confirmation_path(token: token)
        post sign_up_confirmation_path
        delete session_path

        expect { get sign_up_confirmation_path(token: token) }.not_to change(Group, :count)

        expect(response).to redirect_to new_sign_up_path
        expect(flash[:alert]).to eq(SignUpConfirmationsController::INVALID_LINK)
      end

      it "refuses a link past its window, leaving no user and no group" do
        get sign_up_confirmation_path(token: SignUp.mint(email: "starter@example.com", group_name: "Chamber Choir"))

        travel_to SignUp::EXPIRES_IN.from_now + 1.second do
          post sign_up_confirmation_path
        end

        expect(response).to redirect_to new_sign_up_path
        expect(User.where(email: "starter@example.com")).not_to exist
        expect(Group.where(name: "Chamber Choir")).not_to exist
      end

      # The dead-link path drops the token, and this is the example that holds it to that: leaving
      # it behind would hand a second attempt to whoever gets the browser session next. The one
      # path that keeps it is `RecordInvalid`, where the transaction rolled the spend back and the
      # link is still the holder's to retry, which "sends a failed confirmation back to the page"
      # covers.
      it "drops the token from the browser session when the link is dead" do
        get sign_up_confirmation_path(token: SignUp.mint(email: "starter@example.com", group_name: "Chamber Choir"))

        travel_to SignUp::EXPIRES_IN.from_now + 1.second do
          post sign_up_confirmation_path
        end

        expect(session[:sign_up]).to be_nil
      end

      # The other outcome `redeem!` produces. The spend rolls back with the rest, so the link is
      # still live and the page has to come back rather than the form: telling the holder it
      # expired would be false, and would strand a link that still works.
      it "sends a failed confirmation back to the page, with the link still live" do
        token = SignUp.mint(email: "starter@example.com", group_name: "Chamber Choir")
        get sign_up_confirmation_path(token: token)
        SignUp.find_by!(email: "starter@example.com").update_columns(group_name: "")

        post sign_up_confirmation_path

        expect(response).to redirect_to sign_up_confirmation_path(token: token)
        expect(flash[:alert]).to eq(SignUpConfirmationsController::UNFINISHED)
        expect(SignUp.find_by!(email: "starter@example.com").consumed_at).to be_nil
      end

      it "issues a fresh browser session, so one planted before sign-up does not survive it" do
        get sign_up_confirmation_path(token: SignUp.mint(email: "starter@example.com", group_name: "Chamber Choir"))
        planted = session.id.to_s

        post sign_up_confirmation_path

        expect(session.id.to_s).not_to eq(planted)
      end

      it "gives an existing account its group without a second account" do
        create(:user, email: "starter@example.com")
        get sign_up_confirmation_path(token: SignUp.mint(email: "starter@example.com", group_name: "Chamber Choir"))

        expect { post sign_up_confirmation_path }.not_to change(User, :count)

        expect(response).to redirect_to group_url(Group.find_by!(name: "Chamber Choir"))
      end
    end

    # The route that matters most at beta: a new user reaches a group through the confirmation and
    # never through the group form. `SignUp.redeem!` builds the group with no type of its own, so
    # what it gets is whatever the domain the link was opened on implies.
    context "when typing the group from the domain the link was opened on" do
      it "types the group general on an unbranded host" do
        get sign_up_confirmation_path(token: SignUp.mint(email: "starter@example.com", group_name: "Chamber Choir"))

        post sign_up_confirmation_path

        expect(Group.sole.group_type).to eq("general")
      end

      it "types the group a choir on chorifico.com" do
        host! "chorifico.com"
        get sign_up_confirmation_path(token: SignUp.mint(email: "starter@example.com", group_name: "Chamber Choir"))

        post sign_up_confirmation_path

        expect(Group.sole.group_type).to eq("choir")
      end

      it "types the group a choir on a subdomain of chorifico.com" do
        host! "www.chorifico.com"
        get sign_up_confirmation_path(token: SignUp.mint(email: "starter@example.com", group_name: "Chamber Choir"))

        post sign_up_confirmation_path

        expect(Group.sole.group_type).to eq("choir")
      end
    end

    context "when already signed in" do
      it "redirects to the root page without creating a group" do
        sign_in_as(create(:user))
        SignUp.mint(email: "starter@example.com", group_name: "Chamber Choir")

        expect { post sign_up_confirmation_path }.not_to change(Group, :count)

        expect(response).to redirect_to root_path
      end
    end
  end

  # WHY: `config/routes.rb` is drawn into a route set of its own while `Rails.env` answers production, so the application's own routes are never redrawn and both stubs end with the example, as in `spec/requests/styleguides_spec.rb`.
  describe "its routes in production" do
    it "draws no route to the confirmation page" do
      routes = ActionDispatch::Routing::RouteSet.new
      allow(Rails).to receive(:env).and_return(ActiveSupport::EnvironmentInquirer.new("production"))
      allow(Rails.application).to receive(:routes).and_return(routes)

      load Rails.root.join("config/routes.rb")

      expect { routes.recognize_path("/sign_up_confirmation") }.to raise_error ActionController::RoutingError
    end

    it "draws no route to redeeming the link" do
      routes = ActionDispatch::Routing::RouteSet.new
      allow(Rails).to receive(:env).and_return(ActiveSupport::EnvironmentInquirer.new("production"))
      allow(Rails.application).to receive(:routes).and_return(routes)

      load Rails.root.join("config/routes.rb")

      expect { routes.recognize_path("/sign_up_confirmation", method: :post) }.to raise_error ActionController::RoutingError
    end
  end
end
