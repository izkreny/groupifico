require 'rails_helper'

RSpec.describe MailerHelper, type: :helper do
  describe "#mail_button_to" do
    # WHY: the button's colours are a literal copy of the organic theme's primary pair, since mail clients read no CSS custom properties, so this is what fails when the stylesheet moves and the copy does not.
    it "draws the button in the organic theme's primary colours" do
      theme = Object.new.extend(StyleguidesHelper).theme_colours("organic")

      link = Nokogiri::HTML.fragment(helper.mail_button_to("Answer", "http://example.com/answer")).at("a")

      expect(link[:style].split(";").to_h { it.split(":", 2).map(&:strip) }).to include("background-color" => theme.fetch("primary"), "color" => theme.fetch("primary-content"))
    end

    # WHY: GHI-600 AC6.
    it "centres the button in a paragraph of its own" do
      paragraph = Nokogiri::HTML.fragment(helper.mail_button_to("Answer", "http://example.com/answer")).at("p")

      expect(paragraph[:style]).to eq("text-align: center")
      expect(paragraph.at("a[href='http://example.com/answer']").text).to eq("Answer")
    end
  end
end
