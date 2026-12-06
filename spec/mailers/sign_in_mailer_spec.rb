require 'rails_helper'

RSpec.describe SignInMailer, type: :mailer do
  describe "#link" do
    it "addresses the account holder" do
      user = create(:user)

      mail = described_class.link(user)

      expect(mail.to).to eq([ user.email ])
    end

    it "mints the token as it builds, so nothing upstream ever holds the raw value" do
      user = create(:user)

      expect { described_class.link(user).message }
        .to change { user.sign_in_tokens.outstanding.count }.by(1)
    end

    # `filtered_path` filters the query string and never a path segment, so a token in the path
    # reaches the application log in plaintext whatever `filter_parameters` holds. ADR 0004.
    it "carries the token in the query string and never in the path" do
      url = sign_in_link_in(described_class.link(create(:user)))

      expect(url.path).to eq("/sign_in")
      expect(URI.decode_www_form(url.query).to_h).to have_key("token")
    end

    it "carries the destination it is given beside the token" do
      url = sign_in_link_in(described_class.link(create(:user), return_to: "/groups/1/events/2"))

      expect(URI.decode_www_form(url.query).to_h).to include("token", "return_to" => "/groups/1/events/2")
    end

    it "sends a token that signs the addressee in" do
      user = create(:user)

      token = URI.decode_www_form(sign_in_link_in(described_class.link(user)).query).to_h.fetch("token")

      expect(SignInToken.redeem!(token)).to eq(user)
    end

    # The sender and the copy are asserted together because a mail signed by one brand and worded
    # by another undermines the single decision it exists to support: whether to trust the link.
    # WHY: under production's mailer host, which the fallback's brand follows, since the test host is `example.com`.
    it "presents one brand, in the sender and in the copy alike" do
      allow(described_class).to receive(:default_url_options).and_return(host: "chorifico.com")

      mail = described_class.link(create(:user))

      expect(mail[:from].to_s).to eq("Chorifico <hello@chorifico.com>")
      expect(mail.body.encoded).to include("Chorifico")
      expect(mail.body.encoded).not_to include("Groupifico")
    end

    # WHY: GHI-601 AC1.
    it "names the person's group in the subject and on the button" do
      user = create(:member, :active, group: create(:group, name: "Riverside Choir")).user

      mail = described_class.link(user)

      expect(mail.subject).to eq("Your sign-in link for Riverside Choir")
      expect(Nokogiri::HTML(mail.html_part.decoded).at_css("a[href='#{sign_in_link_in(mail)}']").text).to eq("Sign in to Riverside Choir")
    end

    # WHY: GHI-601 AC2.
    it "names the group whose join page the link returns to" do
      user  = create(:member, :active, group: create(:group, name: "Jazz Band")).user
      token = JoinLink.mint(create(:group, name: "Riverside Choir"))

      mail = described_class.link(user, return_to: "/join/new?token=#{token}")

      expect(mail.subject).to eq("Your sign-in link for Riverside Choir")
    end

    # WHY: GHI-601 AC2.
    it "names the group whose invitation the link returns to" do
      user  = create(:member, :active, group: create(:group, name: "Jazz Band")).user
      group = create(:member, :invited, user:, group: create(:group, name: "Riverside Choir")).group

      mail = described_class.link(user, return_to: "/groups/#{group.id}/invitation")

      expect(mail.subject).to eq("Your sign-in link for Riverside Choir")
    end

    # WHY: GHI-601 AC2, since the destination comes from a public form and would otherwise put any group's name into anybody's mail.
    it "names no group from an invitation the person holds no membership for" do
      user  = create(:member, :active, group: create(:group, name: "Jazz Band")).user
      group = create(:group, name: "Riverside Choir")

      mail = described_class.link(user, return_to: "/groups/#{group.id}/invitation")

      expect(mail.subject).to eq("Your sign-in link for Jazz Band")
    end

    # WHY: GHI-601 AC3.
    it "joins two active groups with and, longest membership first" do
      user = create(:user)
      create(:member, :active, user:, group: create(:group, name: "Jazz Band"), status_starts_on: Date.new(2026, 6, 1))
      create(:member, :active, user:, group: create(:group, name: "Riverside Choir"), status_starts_on: Date.new(2025, 3, 1))

      mail = described_class.link(user)

      expect(mail.subject).to eq("Your sign-in link for Riverside Choir and Jazz Band")
    end

    # WHY: GHI-601 AC3.
    it "names the two longest of three active groups and trails off" do
      user = create(:user)
      create(:member, :active, user:, group: create(:group, name: "Brass Quintet"), status_starts_on: Date.new(2026, 10, 1))
      create(:member, :active, user:, group: create(:group, name: "Jazz Band"), status_starts_on: Date.new(2026, 6, 1))
      create(:member, :active, user:, group: create(:group, name: "Riverside Choir"), status_starts_on: Date.new(2025, 3, 1))

      mail = described_class.link(user)

      expect(mail.subject).to eq("Your sign-in link for Riverside Choir, Jazz Band, ...")
    end

    # WHY: GHI-601 AC3.
    it "leaves out groups the person is paused in, has left or is only invited to" do
      user = create(:user)
      create(:member, :paused, user:, group: create(:group, name: "Jazz Band"))
      create(:member, :inactive, user:, group: create(:group, name: "Brass Quintet"))
      create(:member, :invited, user:, group: create(:group, name: "Chamber Choir"))
      create(:member, :active, user:, group: create(:group, name: "Riverside Choir"))

      mail = described_class.link(user)

      expect(mail.subject).to eq("Your sign-in link for Riverside Choir")
    end

    # WHY: GHI-601 AC4, the test host `example.com` being a general brand's domain.
    it "names the brand when there is no active group and none to return to" do
      user = create(:member, :paused, group: create(:group, name: "Jazz Band")).user

      mail = described_class.link(user)

      expect(mail.subject).to eq("Your sign-in link for Groupifico")
      expect(mail.text_part.decoded).to start_with("Sign in to Groupifico:")
    end

    # WHY: GHI-601 N1, a destination that names no group falling through to the person's groups.
    it "names the person's groups when the link returns to a page that names no group" do
      user = create(:member, :active, group: create(:group, name: "Riverside Choir")).user

      mail = described_class.link(user, return_to: "/groups/1/events/2")

      expect(mail.subject).to eq("Your sign-in link for Riverside Choir")
    end

    # WHY: GHI-601 N1, since the destination comes from a public form and a raise in the job would send no mail at all.
    it "still sends the link when the destination matches no route" do
      user = create(:member, :active, group: create(:group, name: "Riverside Choir")).user

      mail = described_class.link(user, return_to: "/nowhere/at/all")

      expect(mail.subject).to eq("Your sign-in link for Riverside Choir")
    end

    # WHY: GHI-601 N1, for the reason the unroutable destination gives; `url_from` lets this one through.
    it "still sends the link when the join page's query cannot be parsed" do
      user = create(:member, :active, group: create(:group, name: "Riverside Choir")).user

      mail = described_class.link(user, return_to: "/join/new?token=%")

      expect(mail.subject).to eq("Your sign-in link for Riverside Choir")
    end

    # WHY: GHI-601 N1, for the reason the unroutable destination gives.
    it "still sends the link when the destination is no URI at all" do
      user = create(:member, :active, group: create(:group, name: "Riverside Choir")).user

      mail = described_class.link(user, return_to: "http://[bad")

      expect(mail.subject).to eq("Your sign-in link for Riverside Choir")
    end

    # WHY: GHI-600 AC1.
    it "sets the HTML part's body text at 16px" do
      mail = described_class.link(create(:user))

      expect(mail.html_part.decoded).to include("body { font-size: 16px; }")
    end

    # WHY: GHI-600 AC2 and GHI-600 AC3, the button's styles inline on the link so a client that drops the style block still draws it, and no image standing in for it.
    it "draws the sign-in link as a button, without an image" do
      mail = described_class.link(create(:member, :active, group: create(:group, name: "Riverside Choir")).user)

      link = Nokogiri::HTML(mail.html_part.decoded).at_css("a[href='#{sign_in_link_in(mail)}']")

      expect(link.text).to eq("Sign in to Riverside Choir")
      expect(link[:style].split(";").to_h { it.split(":", 2).map(&:strip) }).to include("background-color", "color", "padding", "border-radius")
      expect(mail.html_part.decoded).not_to include("<img")
    end

    # WHY: GHI-600 AC4 and GHI-601 AC8.
    it "shows the link in the text part as its words, a colon and the URL on the next line" do
      mail = described_class.link(create(:member, :active, group: create(:group, name: "Riverside Choir")).user)

      expect(mail.text_part.decoded).to match(/^Sign in to Riverside Choir:\r?\n#{Regexp.escape(sign_in_link_in(mail).to_s)}\r?$/)
    end
  end
end
