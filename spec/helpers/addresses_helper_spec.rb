require 'rails_helper'

RSpec.describe AddressesHelper, type: :helper do
  describe "#address_summary" do
    it "reads as one line: the street, then the postcode and city" do
      address = build_stubbed(:address, street_name: "Obala", building_number: "14", postal_code: "10000", city: "Zagreb")

      expect(helper.address_summary(address)).to eq "Obala 14, 10000 Zagreb"
    end

    it "opens on the city rather than on a comma when the street is unwritten" do
      address = build_stubbed(:address, street_name: nil, building_number: nil, postal_code: "10000", city: "Zagreb")

      expect(helper.address_summary(address)).to eq "10000 Zagreb"
    end

    it "is empty for an address that is a name and nothing else" do
      address = build_stubbed(:address, street_name: nil, building_number: nil, postal_code: nil, city: nil)

      expect(helper.address_summary(address)).to eq ""
    end
  end

  describe "#address_short" do
    # WHY: GHI-522 AC7.
    it "reads as the street, its number and the city, without the postcode" do
      address = build_stubbed(:address, street_name: "Obala", building_number: "14", postal_code: "10000", city: "Zagreb")

      expect(helper.address_short(address, home: nil)).to eq "Obala 14, Zagreb"
    end

    # WHY: GHI-522 AC7.
    it "leaves no stray comma where the street is unwritten" do
      address = build_stubbed(:address, street_name: nil, building_number: "", city: "Zagreb")

      expect(helper.address_short(address, home: nil)).to eq "Zagreb"
    end

    # WHY: GHI-522 AC8.
    it "ends on the country for a place outside the group's own" do
      address = build_stubbed(:address, street_name: "Obala", building_number: "14", city: "Ljubljana", country_code: "SI")

      expect(helper.address_short(address, home: build_stubbed(:address, country_code: "HR"))).to eq "Obala 14, Ljubljana, SI"
    end

    # WHY: GHI-522 AC8.
    it "leaves out the country the group's own address is in" do
      address = build_stubbed(:address, street_name: "Obala", building_number: "14", city: "Zagreb", country_code: "HR")

      expect(helper.address_short(address, home: build_stubbed(:address, country_code: "HR"))).to eq "Obala 14, Zagreb"
    end

    # WHY: GHI-522 AC8. Only the comparison ignores the spelling, so the line reads as the place's own screen does.
    it "draws a country abroad as it was typed" do
      address = build_stubbed(:address, city: "Trieste", country_code: "Italy")

      expect(helper.address_short(address, home: build_stubbed(:address, country_code: "HR"))).to eq "Trieste, Italy"
    end

    # WHY: GHI-522 AC8. The country is free text, so the same one typed two ways must not read as two.
    it "takes a country typed in lowercase, with a space, as the one the group is in" do
      address = build_stubbed(:address, city: "Zagreb", country_code: "hr ")

      expect(helper.address_short(address, home: build_stubbed(:address, country_code: "HR"))).to eq "Zagreb"
    end

    # WHY: GHI-522 AC8. The same the other way round, so neither address has to be saved again to match.
    it "takes the group's own country typed in lowercase, with a space, as the one the place is in" do
      address = build_stubbed(:address, city: "Zagreb", country_code: "HR")

      expect(helper.address_short(address, home: build_stubbed(:address, country_code: "hr "))).to eq "Zagreb"
    end

    # WHY: GHI-522 AC9.
    it "leaves out the country where the group's own address has none" do
      address = build_stubbed(:address, city: "Ljubljana", country_code: "SI")

      expect(helper.address_short(address, home: build_stubbed(:address, country_code: ""))).to eq "Ljubljana"
    end

    # WHY: GHI-522 AC9.
    it "leaves out the country where the group has no address" do
      address = build_stubbed(:address, city: "Ljubljana", country_code: "SI")

      expect(helper.address_short(address, home: nil)).to eq "Ljubljana"
    end

    # WHY: GHI-522 AC9.
    it "draws no country for a place that has none" do
      address = build_stubbed(:address, city: "Ljubljana", country_code: nil)

      expect(helper.address_short(address, home: build_stubbed(:address, country_code: "HR"))).to eq "Ljubljana"
    end
  end

  describe "#address_map_url" do
    it "searches on the coordinates where the record carries them" do
      address = build_stubbed(:address, name: "Village Hall", country_code: "GB", latitude: 51.5, longitude: -0.12)

      expect(helper.address_map_url(address)).to eq "https://www.google.com/maps/search/?api=1&query=51.5%2C-0.12"
    end

    # WHY: GHI-522 AC11.
    it "searches on the country too where the place has one" do
      address = build_stubbed(:address, name: "Village Hall", country_code: "GB", latitude: nil, longitude: nil)

      expect(helper.address_map_url(address)).to eq "https://www.google.com/maps/search/?api=1&query=Village+Hall%2C+GB"
    end

    it "searches on the written address where it does not" do
      address = build_stubbed(:address, name: "Village Hall", street_name: "High Street", building_number: "2", city: "Ur", latitude: nil, longitude: nil)

      expect(helper.address_map_url(address)).to eq "https://www.google.com/maps/search/?api=1&query=Village+Hall%2C+High+Street%2C+2%2C+Ur"
    end
  end
end
