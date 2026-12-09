require 'rails_helper'

RSpec.describe User, type: :model do
  describe "(associations)" do
    it { is_expected.to have_many(:sessions).dependent(:destroy) }
    it { is_expected.to have_many(:sign_in_tokens).dependent(:destroy) }
    it { is_expected.to have_one(:profile).class_name("UserProfile").dependent(:destroy) }
    it { is_expected.to have_many(:members).dependent(:destroy) }
    it { is_expected.to have_many(:groups).through(:members) }
    it { is_expected.to have_many(:feedbacks).dependent(:destroy) }
  end

  describe "#current_groups" do
    it "holds the groups the user is active or paused in, and neither one they left nor one they are invited to" do
      user    = create(:user)
      active  = create(:member, :active, user:).group
      paused  = create(:member, :paused, user:).group
      create(:member, :inactive, user:)
      create(:member, :invited, user:)

      expect(user.current_groups).to contain_exactly(active, paused)
    end
  end

  describe "(validations)" do
    it { is_expected.to normalize(:email).from(" NAME@XYZ.COM\t\n").to("name@xyz.com") }
    it { is_expected.to validate_presence_of(:email) }
    it { is_expected.to validate_length_of(:email).is_at_most(250) }
    it { is_expected.to allow_values("Full.Name@some.crazy.domain", "username@local").for(:email) }
    it { is_expected.not_to allow_values("Full.Name.at.another.bizarre.domain", "username").for(:email) }

    describe "(uniqueness)" do
      subject { create(:user) }

      it { is_expected.to validate_uniqueness_of(:email).case_insensitive }
    end
  end

  describe "(sign-in links outstanding when the address changes)" do
    it "consumes them, because they were sent where this account no longer answers" do
      user = create(:user)
      token = SignInToken.mint(user)

      user.update!(email: "moved.on@example.com")

      expect { SignInToken.redeem!(token) }.to raise_error(SignInToken::InvalidToken)
    end

    # `email` is the only attribute this table carries today, so without this the guard on the
    # callback would be indistinguishable from no guard at all, and the first column added would
    # start invalidating live links for nothing.
    it "leaves them alone when the record is saved without the address changing" do
      user = create(:user)
      token = SignInToken.mint(user)

      user.update!(updated_at: 1.minute.from_now)

      expect(SignInToken.redeem!(token)).to eq(user)
    end
  end

  describe "#solely_owned_groups" do
    it "answers a group whose only active owner is this user" do
      member = create(:member, :owner)

      expect(member.user.solely_owned_groups).to contain_exactly(member.group)
    end

    it "answers a group whose other owner is paused, who cannot restore themselves" do
      member = create(:member, :owner)
      create(:member, :owner, :paused, group: member.group)

      expect(member.user.solely_owned_groups).to contain_exactly(member.group)
    end

    it "answers a group whose other holder of the owner role is invited, who has not been let in" do
      member = create(:member, :owner)
      create(:member, :owner, :invited, group: member.group)

      expect(member.user.solely_owned_groups).to contain_exactly(member.group)
    end

    it "answers every group the user owns alone, because each one has to be handed over" do
      member = create(:member, :owner)
      second = create(:member, :owner, user: member.user)

      expect(member.user.solely_owned_groups).to contain_exactly(member.group, second.group)
    end

    it "omits a group with a second active owner" do
      member = create(:member, :owner)
      create(:member, :owner, group: member.group)

      expect(member.user.solely_owned_groups).to be_empty
    end

    it "omits a group the user belongs to without the owner role" do
      member = create(:member)
      create(:member, :owner, group: member.group)

      expect(member.user.solely_owned_groups).to be_empty
    end

    it "omits a group the user owns from a membership that is no longer active" do
      member = create(:member, :owner, :inactive)

      expect(member.user.solely_owned_groups).to be_empty
    end
  end

  describe "#groups_left_on_deletion" do
    it "answers a group the user belongs to, and one they own beside another active owner" do
      member = create(:member)
      co_owned = create(:member, :owner, user: member.user)
      create(:member, :owner, group: co_owned.group)

      expect(member.user.groups_left_on_deletion).to contain_exactly(member.group, co_owned.group)
    end

    it "omits a group the user owns alone, which blocks the deletion instead" do
      member = create(:member, :owner)

      expect(member.user.groups_left_on_deletion).to be_empty
    end

    it "omits a group the user has already left" do
      member = create(:member, :inactive)

      expect(member.user.groups_left_on_deletion).to be_empty
    end
  end

  describe "(the last owner's account)" do
    it "refuses to be destroyed, leaving the user and every membership standing" do
      member = create(:member, :owner)

      expect(member.user.destroy).to be(false)
      expect(described_class.exists?(member.user_id)).to be(true)
      expect(Member.exists?(member.id)).to be(true)
    end

    it "is destroyed when every group it owns has another active owner" do
      member = create(:member, :owner)
      create(:member, :owner, group: member.group)

      expect { member.user.destroy }.to change(described_class, :count).by(-1)
    end

    it "is destroyed when it owns no group at all" do
      user = create(:member).user

      expect { user.destroy }.to change(described_class, :count).by(-1)
    end
  end

  describe "(feedback on deletion)" do
    it "takes the user's feedback and its screenshots with the account" do
      feedback = create(:feedback, screenshots: [ Rack::Test::UploadedFile.new(file_fixture("screenshot-1.png"), "image/png") ])

      expect { feedback.user.destroy }.to change(Feedback, :count).by(-1)
        .and change(ActiveStorage::Attachment, :count).by(-1)
    end
  end

  describe "(profile creation invariant)" do
    it "builds and persists a profile automatically when created" do
      user = create(:user)

      expect(user.profile).to be_a(UserProfile).and be_persisted
    end

    it "is invalid, with the error on :profile, when build_profile is stubbed out as the presence backstop" do
      user = build(:user, :not_set_up)
      allow(user).to receive(:build_profile)

      expect(user).not_to be_valid
      expect(user.errors[:profile]).to be_present
    end
  end

  describe "(the members list order when the address changes)" do
    # WHY: GHI-614 AC3.
    it "moves a member whose profile has no name to the place the name read from the new address takes" do
      group  = create(:group)
      create(:member, group:, user: create(:user, first_name: "Marko", last_name: "Kovač"))
      create(:member, group:, user: create(:user, first_name: "Ana", last_name: "Horvat"))
      member = create(:member, group:, user: create(:user, :not_set_up, email: "zed@example.com"))

      member.user.update!(email: "ante@example.com")

      expect(Member.where(group:).alphabetically.preloaded.map(&:full_name)).to eq [ "Ana Horvat", "Ante", "Marko Kovač" ]
    end
  end
end
