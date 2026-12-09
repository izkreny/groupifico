require 'rails_helper'

RSpec.describe UserProfile, type: :model do
  describe "(associations)" do
    it { is_expected.to belong_to(:user) }
    it { is_expected.to accept_nested_attributes_for(:user).update_only(true) }
  end

  describe "(validations)" do
    it { is_expected.to validate_length_of(:first_name).is_at_most(250) }
    it { is_expected.to validate_length_of(:last_name).is_at_most(250) }
    it { is_expected.to validate_length_of(:mobile_phone).is_at_most(50) }
    it { is_expected.to normalize(:mobile_phone).from(" \t\n").to(nil) }

    describe "(uniqeness)" do
      subject { create(:user_profile) }

      it { is_expected.to validate_uniqueness_of(:mobile_phone).case_insensitive.allow_nil }
      it { is_expected.to validate_uniqueness_of(:user_id) }
    end

    # WHY: #472 AC3 and AC5. The profile form and the member import save in `:setup`, so a first name, a last name and a mobile are all required there.
    describe "(setup)" do
      it { is_expected.to validate_presence_of(:first_name).on(:setup) }
      it { is_expected.to validate_presence_of(:mobile_phone).on(:setup) }
      it { is_expected.to validate_presence_of(:last_name).on(:setup) }

      it "accepts the empty profile an email-only invitation leaves, outside setup" do
        expect(build(:user_profile, user: build(:user, :not_set_up))).to be_valid
      end
    end
  end

  describe "#setup?" do
    it "is true with a first name, a last name and a mobile" do
      expect(build(:user_profile, first_name: "Nick", last_name: "Cave", mobile_phone: "+385911111111")).to be_setup
    end

    it "is false without a first name" do
      expect(build(:user_profile, first_name: nil, last_name: "Cave", mobile_phone: "+385911111111")).not_to be_setup
    end

    # WHY: #472 AC5.
    it "is false without a last name" do
      expect(build(:user_profile, first_name: "Nick", last_name: nil, mobile_phone: "+385911111111")).not_to be_setup
    end

    it "is false without a mobile" do
      expect(build(:user_profile, first_name: "Nick", last_name: "Cave", mobile_phone: nil)).not_to be_setup
    end
  end

  describe "#full_name" do
    context "when neither first nor last name is present" do
      # WHY: GHI-536 AC1.
      it "reads the address's part before the @ as words split on its dots, each capitalised" do
        nameless = build(:user_profile, user: build(:user, :not_set_up, email: "new.person@example.com"))

        expect(nameless.full_name).to eq "New Person"
      end

      # WHY: GHI-536 AC3.
      it "reads a part with no dot as one capitalised word" do
        nameless = build(:user_profile, user: build(:user, :not_set_up, email: "casey@example.com"))

        expect(nameless.full_name).to eq "Casey"
      end

      it "splits on underscores as on dots, keeping a hyphen inside a word" do
        nameless = build(:user_profile, user: build(:user, :not_set_up, email: "new_person-x@example.com"))

        expect(nameless.full_name).to eq "New Person-x"
      end

      it "drops a plus sub-address, which names the same person" do
        nameless = build(:user_profile, user: build(:user, :not_set_up, email: "casey+band@example.com"))

        expect(nameless.full_name).to eq "Casey"
      end

      it "drops digits" do
        nameless = build(:user_profile, user: build(:user, :not_set_up, email: "anna.smith1990@example.com"))

        expect(nameless.full_name).to eq "Anna Smith"
      end

      it "keeps a part of digits alone as typed" do
        nameless = build(:user_profile, user: build(:user, :not_set_up, email: "1234@example.com"))

        expect(nameless.full_name).to eq "1234"
      end

      # The email format admits a leading or doubled dot, and neither may draw an empty word.
      it "draws no empty word from a leading or doubled dot" do
        nameless = build(:user_profile, user: build(:user, :not_set_up, email: ".new..person@example.com"))

        expect(nameless.full_name).to eq "New Person"
      end

      # The email format admits a part made only of dots, and the avatar and the row's link both need a name to show.
      it "keeps a part with no word in it as typed" do
        nameless = build(:user_profile, user: build(:user, :not_set_up, email: "...@example.com"))

        expect(nameless.full_name).to eq "..."
      end
    end

    context "when the first or last name is present" do
      it "returns the first name if the last name is not present" do
        user_profile_with_only_first_name = build(:user_profile, first_name: "Nick", last_name: nil)

        expect(user_profile_with_only_first_name.full_name).to eq "Nick"
      end

      it "returns the last name if the first name is not present" do
        user_profile_with_only_last_name = build(:user_profile, first_name: nil, last_name: "Cave")

        expect(user_profile_with_only_last_name.full_name).to eq "Cave"
      end

      # WHY: GHI-536 AC4.
      it "returns both first and last names combined when both are present" do
        user_profile_with_first_and_last_name = build(:user_profile, first_name: "Nick", last_name: "Cave")

        expect(user_profile_with_first_and_last_name.full_name).to eq "Nick Cave"
      end

      # WHY: GHI-536 AC4, the name a member gave is never capitalised the way the address is.
      it "keeps a name typed in lower case as typed" do
        expect(build(:user_profile, first_name: "nick", last_name: "cave").full_name).to eq "nick cave"
      end
    end
  end

  describe "#initials" do
    it "takes the first letter of each of both names" do
      expect(build(:user_profile, first_name: "Nick", last_name: "Cave").initials).to eq "NC"
    end

    it "takes one letter when only one name is present" do
      expect(build(:user_profile, first_name: "Nick", last_name: nil).initials).to eq "N"
    end

    # The shell's avatar is the reader's only mark in the header, so a profile with neither name
    # has to show something rather than an empty circle - and it shows the same fallback the name
    # does, which is what makes the two agree.
    # WHY: GHI-536 AC2.
    it "falls back to the name read from the email when neither name is present" do
      nameless = build(:user_profile, first_name: nil, last_name: nil, user: build(:user, email: "new.person@example.com"))

      expect(nameless.initials).to eq "NP"
    end

    # `first_name` is one column, so a middle name arrives inside it and the surname is still the
    # last word. Two letters at most, from the ends rather than from the first two words.
    it "takes the outer two letters when a name carries a middle word" do
      expect(build(:user_profile, first_name: "Anna Maria", last_name: "Cave").initials).to eq "AC"
    end

    it "upcases a name typed in lower case" do
      expect(build(:user_profile, first_name: "nick", last_name: "cave").initials).to eq "NC"
    end
  end

  describe "#short_name" do
    it "takes the first name and the last name's initial when both are present" do
      expect(build(:user_profile, first_name: "Ben", last_name: "Cole").short_name).to eq "Ben C."
    end

    it "upcases the initial of a last name typed in lower case" do
      expect(build(:user_profile, first_name: "Ben", last_name: "cole").short_name).to eq "Ben C."
    end

    # Abbreviating needs both halves: a lone first name shortened would still be the whole of it,
    # and a lone last name shortened would be one letter and a dot, which names nobody.
    it "answers the whole name when only one of the two is present" do
      expect(build(:user_profile, first_name: nil, last_name: "Cole").short_name).to eq "Cole"
    end

    it "falls back to the name read from the email when neither name is present" do
      nameless = build(:user_profile, first_name: nil, last_name: nil, user: build(:user, email: "new.person@example.com"))

      expect(nameless.short_name).to eq "New Person"
    end
  end

  describe "(the members list order when a name changes)" do
    # WHY: GHI-614 AC3.
    it "moves every member of the user to the place their new first name takes" do
      group  = create(:group)
      create(:member, group:, user: create(:user, first_name: "Petra", last_name: "Novak"))
      create(:member, group:, user: create(:user, first_name: "Ana", last_name: "Horvat"))
      member = create(:member, group:, user: create(:user, first_name: "Ivo", last_name: "Kovač"))

      member.user.profile.update!(first_name: "Zvonko")

      expect(Member.where(group:).alphabetically.preloaded.map(&:full_name)).to eq [ "Ana Horvat", "Petra Novak", "Zvonko Kovač" ]
    end

    # WHY: GHI-614 AC3.
    it "moves every member of the user to the place their new last name takes" do
      group  = create(:group)
      create(:member, group:, user: create(:user, first_name: "Ivo", last_name: "Babić"))
      member = create(:member, group:, user: create(:user, first_name: "Ivo", last_name: "Adamić"))

      member.user.profile.update!(last_name: "Cerić")

      expect(Member.where(group:).alphabetically.preloaded.map(&:full_name)).to eq [ "Ivo Babić", "Ivo Cerić" ]
    end
  end
end
