require 'rails_helper'

RSpec.describe "Sessions", type: :request do
  describe "GET /session/new" do
    context "when not signed in" do
      it "renders the sign-in page, asking for an email address and nothing else" do
        get new_session_path

        expect(response.body).to include('type="email"')
        expect(response.body).not_to include('type="password"')
      end

      # The invitation's link, which ADR 0004 makes safe only while opening it sends nothing: a
      # mail filter follows every link in a message before the person does.
      it "fills in the address it is opened with, and mails nothing until the form is submitted" do
        create(:user, email: "added@example.com")

        expect { get new_session_path(email: "added@example.com") }.not_to have_enqueued_mail

        expect(Nokogiri::HTML(response.body).at_css("input[type=email]")["value"]).to eq "added@example.com"
      end

      it "carries the destination it is opened with in a hidden field" do
        get new_session_path(return_to: "/groups/1/events/2")

        expect(Nokogiri::HTML(response.body).at_css("input[type=hidden][name=return_to]")["value"]).to eq "/groups/1/events/2"
      end

      it "renders a form opened with a destination that is not a string, carrying none" do
        get new_session_path(return_to: { a: "b" })

        expect(Nokogiri::HTML(response.body).at_css("input[type=hidden][name=return_to]")["value"]).to be_blank
      end

      # `www.` because only `request.domain` collapses it onto the branded domain, which `Brand` never sees.
      it "names the Chorifico brand in its application name and its masthead on www.chorifico.com" do
        host! "www.chorifico.com"

        get new_session_path
        page = Nokogiri::HTML(response.body)

        expect(page.at_css("meta[name='application-name']")["content"]).to eq "Chorifico"
        expect(page.at_css("body header p").text).to eq "Chorifico"
      end

      it "names the Groupifico brand in its application name and its masthead on a bare IP address" do
        host! "127.0.0.1"

        get new_session_path
        page = Nokogiri::HTML(response.body)

        expect(page.at_css("meta[name='application-name']")["content"]).to eq "Groupifico"
        expect(page.at_css("body header p").text).to eq "Groupifico"
      end

      it "asks who is coming to rehearsal under the masthead on chorifico.com" do
        host! "chorifico.com"

        get new_session_path

        expect(Nokogiri::HTML(response.body).at_css("body header p.text-meta").text).to eq "Who's coming to rehearsal."
      end

      it "asks who is coming to the next event under the masthead on a domain that carries no brand" do
        get new_session_path

        expect(Nokogiri::HTML(response.body).at_css("body header p.text-meta").text).to eq "Who's coming to the next event."
      end

      # Criterion 8: the shell's chrome belongs to a reader inside a group, and this is the
      # signed-out screen it must stay off. The header row itself renders on every screen.
      it "carries none of the shell's chrome" do
        get new_session_path

        expect(response.body).not_to include %(href="#{edit_user_profile_path}")
        expect(response.body).not_to include 'class="dock'
      end

      # Criterion 1 on #245: the two public pages never link to each other. #244 put a link here
      # when it removed the navbar, and said the redesign of this file would own the question;
      # this is the redesign, and the answer is that somebody who reaches a sign-in form believes
      # they already have an account - ADR 0004's identical-answers rule is what tells them what
      # to do instead, in the notice the submission flashes back.
      it "offers no route to sign-up" do
        get new_session_path

        expect(response.body).not_to include new_sign_up_path
      end
    end

    context "when already signed in" do
      it "redirects to the root page instead of offering to sign in again" do
        sign_in_as(create(:user))

        get new_session_path

        expect(response).to redirect_to root_path
      end

      # WHY: #505 AC1, an invitation's link is this form carrying their address and the join page as its destination, and an invitee already signed in to another group must still reach that page rather than a root that lists no group they are invited to.
      it "redirects to the destination it is opened with when it names the address signed in, instead of the root page" do
        user = create(:user, email: "invitee@example.com")
        sign_in_as(user)

        get new_session_path(email: "Invitee@Example.com", return_to: "/groups/1/invitation")

        expect(response).to redirect_to "/groups/1/invitation"
      end

      # WHY: somebody else's link opened under this session names a page this account cannot reach, so it lands on the root as it always did rather than on that page's 404.
      it "redirects to the root page when the link names a different address" do
        sign_in_as(create(:user, email: "someone@example.com"))

        get new_session_path(email: "invitee@example.com", return_to: "/groups/1/invitation")

        expect(response).to redirect_to root_path
      end

      it "redirects a destination that is not a path inside the application to the root page" do
        user = create(:user)
        sign_in_as(user)

        get new_session_path(email: user.email, return_to: "https://other.example/x")

        expect(response).to redirect_to root_path
      end
    end
  end

  describe "POST /session" do
    context "when not signed in" do
      it "enqueues the sign-in link, carrying no destination, for an address that has an account" do
        user = create(:user)

        expect { post session_path, params: { email: user.email } }
          .to have_enqueued_mail(SignInMailer, :link).with(user, return_to: nil)

        expect(response).to redirect_to new_session_path
      end

      it "hands the mail the destination the form carried" do
        user = create(:user)

        expect { post session_path, params: { email: user.email, return_to: "/groups/1/events/2" } }
          .to have_enqueued_mail(SignInMailer, :link).with(user, return_to: "/groups/1/events/2")
      end

      # WHY: #430 AC1, since a member who mistypes their address asks again from the form this sends them back to, and the second link can only carry what that form kept.
      it "sends the form back carrying the destination it was submitted with" do
        post session_path, params: { email: build(:user).email, return_to: "/groups/1/events/2" }

        expect(response).to redirect_to new_session_path(return_to: "/groups/1/events/2")
      end

      it "keeps the destination on the form when the rate limit refuses a submission" do
        10.times { post session_path, params: { email: build(:user).email } }

        post session_path, params: { email: build(:user).email, return_to: "/groups/1/events/2" }

        expect(response).to redirect_to new_session_path(return_to: "/groups/1/events/2")
        expect(flash[:alert]).to eq("Try again later.")
      end

      # WHY: #430 AC2's hygiene half; the guard that decides where somebody lands is the redemption's, and this keeps an off-site value out of the mail altogether.
      it "drops a destination that is not a path inside the application" do
        user = create(:user)

        expect { post session_path, params: { email: user.email, return_to: "https://other.example/x" } }
          .to have_enqueued_mail(SignInMailer, :link).with(user, return_to: nil)
      end

      # The response has to match in status, body and timing, so the mail is enqueued rather than
      # delivered: a path that waits on SMTP is distinguishable however identical the page is.
      it "answers an address with no account identically, and enqueues nothing" do
        user = create(:user)
        stranger = build(:user)

        post session_path, params: { email: user.email }
        known = [ response.status, response.location, flash[:notice] ]

        expect { post session_path, params: { email: stranger.email } }
          .not_to have_enqueued_mail(SignInMailer, :link)

        # Where it lands is in the tuple as well as the status and the copy: it is a field the two
        # paths could differ in, and leaving it out made this weaker than the plain redirect
        # assertion it replaced.
        expect([ response.status, response.location, flash[:notice] ]).to eq(known)
        expect(response).to redirect_to new_session_path
      end

      # Against the words rather than against the constant: comparing the flash to
      # `SessionsController::LINK_SENT` would prove only that one constant equals itself, and #139
      # requires this text to point a person without an account at an invitation. It is also the
      # copy the PR body flags as something `bin/ci` cannot judge, so nothing else covers it.
      it "tells a person with no account how to get one" do
        post session_path, params: { email: build(:user).email }

        expect(flash[:notice]).to eq [ "Check your inbox: if your address has an account, a sign-in link is on its way.", "If nothing arrives, ask your group's owner or an administrator for an invitation." ]
      end

      it "starts no session, because the link has not been followed yet" do
        user = create(:user)

        expect { post session_path, params: { email: user.email } }
          .not_to change(Session, :count)
      end
    end

    context "when already signed in" do
      it "redirects to the root page without enqueueing anything" do
        sign_in_as(create(:user))
        other_user = create(:user)

        expect { post session_path, params: { email: other_user.email } }
          .not_to have_enqueued_mail(SignInMailer, :link)

        expect(response).to redirect_to root_path
      end
    end
  end

  describe "DELETE /session" do
    context "when not signed in" do
      it "redirects to the sign-in page without destroying a session" do
        expect { delete session_path }
          .not_to change(Session, :count)

        expect(response).to redirect_to new_session_path
      end
    end

    context "when successfully signed in" do
      it "destroys the session and redirects to the sign-in page" do
        sign_in_as(create(:user))

        expect { delete session_path }
          .to change(Session, :count).by(-1)

        expect(response).to redirect_to new_session_path
      end

      # WHY: #472 AC2, signing out being the one way off the profile form other than filling it in.
      it "signs out a user whose profile lacks a first name and a mobile" do
        sign_in_as(create(:user, :not_set_up))

        expect { delete session_path }
          .to change(Session, :count).by(-1)

        expect(response).to redirect_to new_session_path
      end
    end
  end

  describe "GET /session" do
    it "is not routable" do
      expect { Rails.application.routes.recognize_path("/session", method: :get) }
        .to raise_error(ActionController::RoutingError)
    end
  end

  describe "GET /session/edit" do
    it "is not routable" do
      expect { Rails.application.routes.recognize_path("/session/edit", method: :get) }
        .to raise_error(ActionController::RoutingError)
    end
  end

  describe "PATCH /session" do
    it "is not routable" do
      expect { Rails.application.routes.recognize_path("/session", method: :patch) }
        .to raise_error(ActionController::RoutingError)
    end
  end

  describe "PUT /session" do
    it "is not routable" do
      expect { Rails.application.routes.recognize_path("/session", method: :put) }
        .to raise_error(ActionController::RoutingError)
    end
  end
end
