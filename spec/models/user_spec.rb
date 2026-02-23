require 'rails_helper'

RSpec.describe User, type: :model do
  describe 'associations' do
    it { is_expected.to have_one(:user_profile).dependent(:destroy) }
    it { is_expected.to have_one(:user_preference).dependent(:destroy) }
    it { is_expected.to have_one(:user_stat).dependent(:destroy) }
    it { is_expected.to have_many(:posts).dependent(:destroy) }
    it { is_expected.to have_many(:comments).dependent(:destroy) }
    it { is_expected.to have_many(:likes).dependent(:destroy) }
    it { is_expected.to have_many(:reposts).dependent(:destroy) }
    it { is_expected.to have_many(:bookmarks).dependent(:destroy) }
    it { is_expected.to have_many(:followships_as_follower).class_name('Followship').dependent(:destroy) }
    it { is_expected.to have_many(:followships_as_followed).class_name('Followship').dependent(:destroy) }
    it { is_expected.to have_many(:blocks_as_blocker).class_name('Block').dependent(:destroy) }
    it { is_expected.to have_many(:blocks_as_blocked).class_name('Block').dependent(:destroy) }
    it { is_expected.to have_many(:notifications_received).class_name('Notification').dependent(:destroy) }
    it { is_expected.to have_many(:notifications_sent).class_name('Notification').dependent(:destroy) }
  end

  describe 'validations' do
    subject { build(:user) }

    it { is_expected.to validate_presence_of(:email) }
    it { is_expected.to validate_uniqueness_of(:email).case_insensitive }
    it { is_expected.to validate_presence_of(:username) }
    it { is_expected.to validate_uniqueness_of(:username).case_insensitive }
    it { is_expected.to validate_length_of(:username).is_at_least(3).is_at_most(30) }
    it { is_expected.to validate_inclusion_of(:account_status).in_array(%w[active suspended deleted]) }

    it 'rejects invalid email format' do
      user = build(:user, email: 'invalid-email')
      expect(user).not_to be_valid
      expect(user.errors[:email]).to be_present
    end

    it 'rejects invalid username format' do
      user = build(:user, username: 'user name!')
      expect(user).not_to be_valid
      expect(user.errors[:username]).to be_present
    end

    it 'requires password with mixed case and digit' do
      user = build(:user, password: 'alllowercase', password_confirmation: 'alllowercase')
      expect(user).not_to be_valid
      expect(user.errors[:password]).to be_present
    end

    it 'accepts valid password' do
      user = build(:user, password: 'Password1', password_confirmation: 'Password1')
      expect(user).to be_valid
    end
  end

  describe 'scopes' do
    let!(:active_user) { create(:user) }
    let!(:deleted_user) { create(:user, :deleted) }
    let!(:verified_user) { create(:user) }
    let!(:unverified_user) { create(:user, :unverified) }

    it '.active returns only active users' do
      expect(User.active).to include(active_user, verified_user, unverified_user)
      expect(User.active).not_to include(deleted_user)
    end

    it '.verified returns only verified users' do
      expect(User.verified).to include(active_user, verified_user)
      expect(User.verified).not_to include(unverified_user)
    end
  end

  describe 'callbacks' do
    it 'creates associated profile, preference, and stat after create' do
      user = create(:user)
      expect(user.user_profile).to be_present
      expect(user.user_preference).to be_present
      expect(user.user_stat).to be_present
    end
  end

  describe '.find_by_username_or_id!' do
    let!(:user) { create(:user, username: 'testuser') }

    it 'finds by numeric id' do
      expect(User.find_by_username_or_id!(user.id.to_s)).to eq(user)
    end

    it 'finds by username' do
      expect(User.find_by_username_or_id!('testuser')).to eq(user)
    end

    it 'raises when not found' do
      expect { User.find_by_username_or_id!('nonexistent') }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end

  describe '#following?' do
    let(:user) { create(:user) }
    let(:other) { create(:user) }

    it 'returns true when following with accepted status' do
      create(:followship, follower: user, followed: other, status: 'accepted')
      expect(user.following?(other)).to be true
    end

    it 'returns false when not following' do
      expect(user.following?(other)).to be false
    end

    it 'returns false when follow is pending' do
      create(:followship, follower: user, followed: other, status: 'pending')
      expect(user.following?(other)).to be false
    end
  end

  describe '#follow_requested?' do
    let(:user) { create(:user) }
    let(:other) { create(:user) }

    it 'returns true when follow request is pending' do
      create(:followship, follower: user, followed: other, status: 'pending')
      expect(user.follow_requested?(other)).to be true
    end

    it 'returns false when no pending request' do
      expect(user.follow_requested?(other)).to be false
    end
  end

  describe '#follow!' do
    let(:user) { create(:user) }
    let(:public_user) { create(:user) }
    let(:private_user) { create(:user, :private_account) }

    it 'creates accepted followship for public user' do
      followship = user.follow!(public_user)
      expect(followship.status).to eq('accepted')
    end

    it 'creates pending followship for private user' do
      followship = user.follow!(private_user)
      expect(followship.status).to eq('pending')
    end

    it 'returns nil when trying to follow self' do
      expect(user.follow!(user)).to be_nil
    end
  end

  describe '#unfollow!' do
    let(:user) { create(:user) }
    let(:other) { create(:user) }

    it 'destroys the followship' do
      create(:followship, follower: user, followed: other)
      expect { user.unfollow!(other) }.to change(Followship, :count).by(-1)
    end
  end

  describe '#blocked? and #blocked_by?' do
    let(:user) { create(:user) }
    let(:other) { create(:user) }

    before { create(:block, blocker: user, blocked: other) }

    it '#blocked? returns true when user blocked other' do
      expect(user.blocked?(other)).to be true
    end

    it '#blocked_by? returns true when other blocked user' do
      expect(other.blocked_by?(user)).to be true
    end

    it '#any_block_between? returns true for either direction' do
      expect(user.any_block_between?(other)).to be true
      expect(other.any_block_between?(user)).to be true
    end
  end

  describe '#blocked_user_ids' do
    let(:user) { create(:user) }
    let(:blocked1) { create(:user) }
    let(:blocked2) { create(:user) }

    before do
      create(:block, blocker: user, blocked: blocked1)
      create(:block, blocker: blocked2, blocked: user)
    end

    it 'returns all blocked user ids in both directions' do
      ids = user.blocked_user_ids
      expect(ids).to include(blocked1.id, blocked2.id)
    end
  end

  describe '#admin?' do
    it 'returns true when is_admin is true' do
      user = create(:user, :admin)
      expect(user.admin?).to be true
    end

    it 'returns false for normal user' do
      user = create(:user)
      expect(user.admin?).to be false
    end
  end

  describe '#active?' do
    it 'returns true for active user' do
      expect(create(:user).active?).to be true
    end

    it 'returns false for suspended user' do
      expect(create(:user, :suspended).active?).to be false
    end
  end

  describe '#private_account?' do
    it 'returns true for private account' do
      user = create(:user, :private_account)
      expect(user.private_account?).to be true
    end

    it 'returns false for public account' do
      user = create(:user)
      expect(user.private_account?).to be false
    end
  end

  describe '#change_username!' do
    let(:user) { create(:user, username: 'oldname') }

    it 'changes username and creates history record' do
      expect {
        user.change_username!('newname', ip_address: '127.0.0.1')
      }.to change(UsernameHistory, :count).by(1)

      expect(user.reload.username).to eq('newname')
    end
  end
end
