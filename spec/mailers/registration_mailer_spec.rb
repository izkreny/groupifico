require 'rails_helper'

RSpec.describe RegistrationMailer, type: :mailer do
  describe "#response_requested" do
    # WHY: GHI-602 AC5.
    it "addresses the member, naming the group and the event in the subject, whoever asked" do
      group = create(:group, name: "Riverside Choir")
      registration = create(:registration, event: create(:event, group:, name: "Spring concert", starts_at: 1.day.from_now), member: create(:member, group:, user: create(:user, email: "asked@example.com")))

      mail = described_class.with(asker_name: "Carla Duke").response_requested(registration)

      expect(mail.to).to eq([ "asked@example.com" ])
      expect(mail.subject).to eq("Riverside Choir: are you coming to Spring concert?")
    end

    # WHY: GHI-602 AC1.
    it "names the member who asked whether they are coming, in both parts, before the event" do
      group = create(:group, name: "Riverside Choir")
      event = create(:event, group:, name: "Spring concert", starts_at: 1.day.from_now)

      mail = described_class.with(asker_name: "Carla Duke").response_requested(create(:registration, event:))

      expect(mail.text_part.decoded).to include("Carla Duke is asking whether you are coming to Spring concert")
      expect(mail.html_part.decoded).to include("Carla Duke is asking whether you are coming to <strong>Spring concert</strong>")
    end

    # WHY: GHI-602 AC1 and GHI-602 AC5.
    it "names the member who asked whether they went, keeping the group in the subject, once the event has ended" do
      group = create(:group, name: "Riverside Choir")
      event = create(:event, group:, name: "Spring concert", starts_at: 2.days.ago, ends_at: 2.days.ago + 2.hours)

      mail = described_class.with(asker_name: "Carla Duke").response_requested(create(:registration, event:))

      expect(mail.subject).to eq("Riverside Choir: did you go to Spring concert?")
      expect(mail.text_part.decoded).to include("Carla Duke is asking whether you went to Spring concert")
      expect(mail.html_part.decoded).to include("Carla Duke is asking whether you went to <strong>Spring concert</strong>")
    end

    # WHY: GHI-602 AC1, the member who asked named over an event's manager who did not.
    it "names the member who asked rather than the event's manager" do
      group = create(:group, name: "Riverside Choir")
      manager = create(:member, group:, user: create(:user, :with_full_profile, first_name: "Bea", last_name: "Kos"))
      event = create(:event, group:, manager:, name: "Spring concert", starts_at: 1.day.from_now)

      mail = described_class.with(asker_name: "Carla Duke").response_requested(create(:registration, event:))

      expect(mail.text_part.decoded).to include("Carla Duke is asking whether you are coming to Spring concert")
      expect(mail.html_part.decoded).to include("Carla Duke is asking whether you are coming to <strong>Spring concert</strong>")
    end

    # WHY: GHI-602 AC3.
    it "names the event's manager when no member asked" do
      group = create(:group, name: "Riverside Choir")
      manager = create(:member, group:, user: create(:user, :with_full_profile, first_name: "Bea", last_name: "Kos"))
      event = create(:event, group:, manager:, name: "Spring concert", starts_at: 1.day.from_now)

      mail = described_class.response_requested(create(:registration, event:))

      expect(mail.text_part.decoded).to include("Bea Kos is asking whether you are coming to Spring concert")
      expect(mail.html_part.decoded).to include("Bea Kos is asking whether you are coming to <strong>Spring concert</strong>")
    end

    # WHY: a job enqueued before the asker travelled in `params` carries none, and still has to deliver once this code runs it.
    it "delivers a job enqueued without an asker, naming the event's manager" do
      manager = create(:member, user: create(:user, :with_full_profile, first_name: "Bea", last_name: "Kos"))
      registration = create(:registration, event: create(:event, group: manager.group, manager:, starts_at: 1.day.from_now), member: create(:member, user: create(:user, email: "asked@example.com")))

      perform_enqueued_jobs { described_class.response_requested(registration).deliver_later }

      expect(ActionMailer::Base.deliveries.sole.text_part.decoded).to include("Bea Kos is asking whether you are coming to")
    end

    # WHY: GHI-602 AC4.
    it "names the group when no member asked and the event has no manager" do
      group = create(:group, name: "Riverside Choir")
      event = create(:event, group:, manager: nil, name: "Spring concert", starts_at: 1.day.from_now)

      mail = described_class.response_requested(create(:registration, event:))

      expect(mail.text_part.decoded).to include("Riverside Choir is asking whether you are coming to Spring concert")
      expect(mail.html_part.decoded).to include("Riverside Choir is asking whether you are coming to <strong>Spring concert</strong>")
    end

    it "states when the event starts, in both parts" do
      event = create(:event, starts_at: Time.zone.local(2026, 11, 13, 18), ends_at: Time.zone.local(2026, 11, 13, 20))

      mail = described_class.response_requested(create(:registration, event:))

      expect(mail.text_part.decoded).to include("Fri 13 Nov · 18:00–20:00")
      expect(mail.html_part.decoded).to include("Fri 13 Nov · 18:00–20:00")
    end

    # WHY: GHI-600 AC7.
    it "joins the event's name and its date with on, both bold in the HTML part" do
      event = create(:event, name: "Spring concert", starts_at: Time.zone.local(2026, 11, 13, 18), ends_at: Time.zone.local(2026, 11, 13, 20))

      mail = described_class.response_requested(create(:registration, event:))

      expect(mail.text_part.decoded).to include("Spring concert on Fri 13 Nov · 18:00–20:00.")
      expect(mail.html_part.decoded).to include("<strong>Spring concert</strong> on <strong>Fri 13 Nov · 18:00–20:00</strong>.")
    end

    it "links to the event's page in both parts" do
      registration = create(:registration)
      url = "http://example.com/groups/#{registration.event.group_id}/events/#{registration.event_id}"

      mail = described_class.response_requested(registration)

      expect(mail.text_part.decoded).to include(url)
      expect(mail.html_part.decoded).to include(%(href="#{url}"))
    end

    # WHY: GHI-601 AC7, since the emailed sign-in link carries the event's page and signing in redirects there.
    it "says signing in brings the member back to the event's page, in both parts" do
      mail = described_class.response_requested(create(:registration))

      expect([ mail.html_part.decoded, mail.text_part.decoded ]).to all(include("If you are not signed in, the link opens the sign-in form first and brings you back to this event's page once you are signed in."))
    end

    it "reaches a member who has never signed in" do
      registration = create(:registration, member: create(:member, user: create(:user, email: "new@example.com", first_signed_in_at: nil)))

      expect(described_class.response_requested(registration).to).to eq([ "new@example.com" ])
    end

    # WHY: the link is the event page, never a credential, so building the mail leaves nothing behind that could expire.
    it "mints no sign-in token" do
      registration = create(:registration)

      expect { described_class.response_requested(registration).message }.not_to change(SignInToken, :count)
    end

    # WHY: GHI-600 AC1.
    it "sets the HTML part's body text at 16px" do
      mail = described_class.response_requested(create(:registration))

      expect(mail.html_part.decoded).to include("body { font-size: 16px; }")
    end

    # WHY: GHI-600 AC2 and GHI-600 AC3, the button's styles inline on the link so a client that drops the style block still draws it, and no image standing in for it; GHI-601 AC7 for its words.
    it "draws the event page's link as a button, without an image" do
      registration = create(:registration)

      mail = described_class.response_requested(registration)

      link = Nokogiri::HTML(mail.html_part.decoded).at_css("a[href='http://example.com/groups/#{registration.event.group_id}/events/#{registration.event_id}']")
      expect(link.text).to eq("Answer")
      expect(link[:style].split(";").to_h { it.split(":", 2).map(&:strip) }).to include("background-color", "color", "padding", "border-radius")
      expect(mail.html_part.decoded).not_to include("<img")
    end

    # WHY: GHI-600 AC4 and GHI-601 AC8.
    it "shows the link in the text part as its words, a colon and the URL on the next line" do
      registration = create(:registration)

      mail = described_class.response_requested(registration)

      expect(mail.text_part.decoded).to match(%r{^Answer:\r?\nhttp://example\.com/groups/#{registration.event.group_id}/events/#{registration.event_id}\r?$})
    end
  end
end
