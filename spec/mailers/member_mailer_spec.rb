require 'rails_helper'

RSpec.describe MemberMailer, type: :mailer do
  describe "#invitation" do
    # WHY: GHI-601 AC6 for the subject's words.
    it "addresses the person invited, naming the group" do
      member = create(:member, :invited, user: create(:user, email: "added@example.com"), group: create(:group, name: "Riverside Choir"))

      mail = described_class.invitation(member)

      expect(mail.to).to eq([ "added@example.com" ])
      expect(mail.subject).to eq("Invitation to join Riverside Choir")
    end

    # WHY: #505 AC1, the link signing them in through the sign-in form and opening the group's join page, the address and the destination both in the query string and never in the path, because `filtered_path` filters only the query string. ADR 0004.
    it "links to the sign-in form carrying the address and the group's join page in the query string" do
      member = create(:member, :invited, user: create(:user, email: "added@example.com"))

      url = sign_in_form_link_in(described_class.invitation(member))

      expect(url.path).to eq("/session/new")
      expect(URI.decode_www_form(url.query).to_h).to eq("email" => "added@example.com", "return_to" => "/groups/#{member.group_id}/invitation")
    end

    # WHY: GHI-601 AC6, the button now naming the group the sentence named.
    it "drops the sentence naming the invitation and keeps the paragraph about the link, in both parts" do
      mail = described_class.invitation(create(:member, :invited, group: create(:group, name: "Riverside Choir")))

      expect(mail.html_part.decoded).not_to include("You are invited to join")
      expect(mail.text_part.decoded).not_to include("You are invited to join")
      expect([ mail.html_part.decoded, mail.text_part.decoded ]).to all(include("The link opens the sign-in form with your address already in it, and it does not expire."))
    end

    # The link is not a credential, so building the mail leaves nothing behind that could expire.
    it "mints no sign-in token" do
      member = create(:member, :invited)

      expect { described_class.invitation(member).message }.not_to change(SignInToken, :count)
    end

    # WHY: GHI-600 AC1.
    it "sets the HTML part's body text at 16px" do
      mail = described_class.invitation(create(:member, :invited))

      expect(mail.html_part.decoded).to include("body { font-size: 16px; }")
    end

    # WHY: GHI-600 AC2 and GHI-600 AC3, the button's styles inline on the link so a client that drops the style block still draws it, and no image standing in for it; GHI-601 AC6 for its words.
    it "draws the sign-in form's link as a button, without an image" do
      mail = described_class.invitation(create(:member, :invited, group: create(:group, name: "Riverside Choir")))

      link = Nokogiri::HTML(mail.html_part.decoded).at_css("a[href='#{sign_in_form_link_in(mail)}']")

      expect(link.text).to eq("Sign in to join Riverside Choir")
      expect(link[:style].split(";").to_h { it.split(":", 2).map(&:strip) }).to include("background-color", "color", "padding", "border-radius")
      expect(mail.html_part.decoded).not_to include("<img")
    end

    # WHY: GHI-600 AC4 and GHI-601 AC8.
    it "shows the link in the text part as its words, a colon and the URL on the next line" do
      mail = described_class.invitation(create(:member, :invited, group: create(:group, name: "Riverside Choir")))

      expect(mail.text_part.decoded).to match(/^Sign in to join Riverside Choir:\r?\n#{Regexp.escape(sign_in_form_link_in(mail).to_s)}\r?$/)
    end
  end
end
