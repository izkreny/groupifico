require 'rails_helper'

RSpec.describe SignUpMailer, type: :mailer do
  describe "#link" do
    it "addresses the person who asked" do
      mail = described_class.link("starter@example.com", "Chamber Choir")

      expect(mail.to).to eq([ "starter@example.com" ])
    end

    # WHY: GHI-601 AC5.
    it "names the group it would start in the subject" do
      mail = described_class.link("starter@example.com", "Chamber Choir")

      expect(mail.subject).to eq("Finish starting Chamber Choir")
    end

    # The row is written here rather than in the controller, so `POST /sign_up` returns having
    # written nothing at all. It could not be otherwise: the row stores only a digest, so a token
    # minted upstream could never be recovered to put in the URL.
    it "records the request as it builds, which nothing upstream does" do
      expect { described_class.link("starter@example.com", "Chamber Choir").message }
        .to change { SignUp.outstanding.where(email: "starter@example.com").count }.by(1)
    end

    # `filtered_path` filters the query string and never a path segment, so a token in the path
    # reaches the application log in plaintext whatever `filter_parameters` holds. ADR 0004.
    it "carries the token in the query string and never in the path" do
      url = confirmation_url_from(described_class.link("starter@example.com", "Chamber Choir"))

      expect(url.path).to eq("/sign_up_confirmation")
      expect(URI.decode_www_form(url.query).to_h).to have_key("token")
    end

    it "names the group, so the mail says what the link would create" do
      mail = described_class.link("starter@example.com", "Chamber Choir")

      expect(mail.body.encoded).to include("Chamber Choir")
    end

    it "sends a token that creates the group it named" do
      mail = described_class.link("starter@example.com", "Chamber Choir")

      token = URI.decode_www_form(confirmation_url_from(mail).query).to_h.fetch("token")

      expect(SignUp.redeem!(token).group.name).to eq("Chamber Choir")
    end

    # WHY: GHI-600 AC1.
    it "sets the HTML part's body text at 16px" do
      mail = described_class.link("starter@example.com", "Chamber Choir")

      expect(mail.html_part.decoded).to include("body { font-size: 16px; }")
    end

    # WHY: GHI-600 AC2 and GHI-600 AC3, the button's styles inline on the link so a client that drops the style block still draws it, and no image standing in for it; GHI-601 AC5 for its words.
    it "draws the confirmation link as a button, without an image" do
      mail = described_class.link("starter@example.com", "Chamber Choir")

      link = Nokogiri::HTML(mail.html_part.decoded).at_css("a[href='#{confirmation_url_from(mail)}']")

      expect(link.text).to eq("Finish starting Chamber Choir")
      expect(link[:style].split(";").to_h { it.split(":", 2).map(&:strip) }).to include("background-color", "color", "padding", "border-radius")
      expect(mail.html_part.decoded).not_to include("<img")
    end

    # WHY: GHI-600 AC4 and GHI-601 AC8.
    it "shows the link in the text part as its words, a colon and the URL on the next line" do
      mail = described_class.link("starter@example.com", "Chamber Choir")

      expect(mail.text_part.decoded).to match(/^Finish starting Chamber Choir:\r?\n#{Regexp.escape(confirmation_url_from(mail).to_s)}\r?$/)
    end
  end

  private
    def confirmation_url_from(mail)
      URI.parse(mail.body.encoded[%r{https?://\S+?/sign_up_confirmation\?token=[\w\-]+}])
    end
end
