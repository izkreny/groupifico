require 'rails_helper'

RSpec.describe Address, type: :model do
  describe "(associations)" do
    it { is_expected.to have_one(:group) }
    it { is_expected.to have_many(:events) }
  end

  describe "(validations)" do
    it { is_expected.to validate_presence_of(:name) }
    it { is_expected.to validate_length_of(:building_number).is_at_most(250) }
    it { is_expected.to validate_length_of(:city).is_at_most(250) }
    it { is_expected.to validate_length_of(:name).is_at_most(250) }
    it { is_expected.to validate_length_of(:street_name).is_at_most(250) }
    it { is_expected.to validate_length_of(:postal_code).is_at_most(100) }
    it { is_expected.to validate_length_of(:state_code).is_at_most(50) }
    it { is_expected.to validate_length_of(:country_code).is_at_most(5) }
    it { is_expected.to validate_numericality_of(:latitude).allow_nil }
    it { is_expected.to validate_numericality_of(:longitude).allow_nil }
  end

  describe "#owning_group" do
    it "is the group that calls the address home" do
      address = create(:address)
      group   = create(:group, address:)

      expect(address.owning_group).to eq group
    end

    it "is the group whose events use an address no group calls home" do
      address = create(:address)
      event   = create(:event, address:)

      expect(address.owning_group).to eq event.group
    end

    it "is nil for an address nothing points at" do
      expect(create(:address).owning_group).to be_nil
    end
  end

  # WHY: GHI-522 AC10. Only a place with just a name is plain text, so any one other field is enough to make it more than a name.
  describe "#name_only?" do
    it "is true for an address with nothing written but its name" do
      address = build_stubbed(:address, name: "Community Hall", street_name: "", city: nil)

      expect(address).to be_name_only
    end

    it "is false for an address with a street name and nothing else" do
      expect(build_stubbed(:address, street_name: "Obala")).not_to be_name_only
    end

    it "is false for an address with a building number and nothing else" do
      expect(build_stubbed(:address, building_number: "14")).not_to be_name_only
    end

    it "is false for an address with a state and nothing else" do
      expect(build_stubbed(:address, state_code: "NY")).not_to be_name_only
    end

    it "is false for an address with a country and nothing else" do
      expect(build_stubbed(:address, country_code: "SI")).not_to be_name_only
    end

    it "is false for an address with coordinates and nothing else" do
      expect(build_stubbed(:address, latitude: 0.0, longitude: 0.0)).not_to be_name_only
    end
  end
end
