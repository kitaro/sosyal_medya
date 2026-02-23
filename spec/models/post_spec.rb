require 'rails_helper'

RSpec.describe Post, type: :model do
  describe 'associations' do
    it { is_expected.to belong_to(:user) }
    it { is_expected.to belong_to(:primary_category).class_name('Category').optional }
    it { is_expected.to have_many(:comments).dependent(:destroy) }
    it { is_expected.to have_many(:likes).dependent(:destroy) }
    it { is_expected.to have_many(:reposts) }
    it { is_expected.to have_many(:bookmarks).dependent(:destroy) }
    it { is_expected.to have_many(:post_images).dependent(:destroy) }
    it { is_expected.to have_many(:reports) }
  end

  describe 'validations' do
    it { is_expected.to validate_length_of(:content).is_at_most(5000) }
    it { is_expected.to validate_inclusion_of(:visibility).in_array(%w[public followers private]) }
  end

  describe 'default scope (soft delete)' do
    let!(:post) { create(:post) }

    it 'excludes soft-deleted posts from default scope' do
      post.update_columns(deleted_at: Time.current)
      expect(Post.all).not_to include(post)
    end

    it 'includes soft-deleted posts with .with_deleted' do
      post.update_columns(deleted_at: Time.current)
      expect(Post.with_deleted).to include(post)
    end
  end

  describe 'scopes' do
    let!(:active_user) { create(:user) }
    let!(:deleted_user) { create(:user, :deleted) }
    let!(:public_post) { create(:post, user: active_user, visibility: 'public') }
    let!(:private_post) { create(:post, user: active_user, visibility: 'private') }
    let!(:deleted_user_post) { create(:post, user: deleted_user, visibility: 'public') }

    it '.from_active_users excludes posts from non-active users' do
      expect(Post.from_active_users).to include(public_post, private_post)
      expect(Post.from_active_users).not_to include(deleted_user_post)
    end

    it '.visible_to_public returns only public posts from active users' do
      expect(Post.visible_to_public).to include(public_post)
      expect(Post.visible_to_public).not_to include(private_post, deleted_user_post)
    end
  end

  describe 'callbacks' do
    it 'assigns a short_code before create' do
      post = create(:post)
      expect(post.short_code).to be_present
    end

    it 'sets default visibility to public' do
      post = Post.new(user: create(:user), content: 'test')
      post.valid?
      expect(post.visibility).to eq('public')
    end

    it 'increments user posts_count on create' do
      user = create(:user)
      expect {
        create(:post, user: user)
      }.to change { user.stat.reload.posts_count }.by(1)
    end
  end

  describe '#visible_to?' do
    let(:owner) { create(:user) }
    let(:viewer) { create(:user) }
    let(:follower) { create(:user) }

    before do
      create(:followship, follower: follower, followed: owner, status: 'accepted')
    end

    it 'returns true for post owner' do
      post = create(:post, user: owner, visibility: 'private')
      expect(post.visible_to?(owner)).to be true
    end

    it 'returns true for public post' do
      post = create(:post, user: owner, visibility: 'public')
      expect(post.visible_to?(viewer)).to be true
    end

    it 'returns false for private post to non-owner' do
      post = create(:post, user: owner, visibility: 'private')
      expect(post.visible_to?(viewer)).to be false
    end

    it 'returns true for followers-only post to follower' do
      post = create(:post, user: owner, visibility: 'followers')
      expect(post.visible_to?(follower)).to be true
    end

    it 'returns false for followers-only post to non-follower' do
      post = create(:post, user: owner, visibility: 'followers')
      expect(post.visible_to?(viewer)).to be false
    end

    it 'returns false when viewer has blocked the owner' do
      create(:block, blocker: viewer, blocked: owner)
      post = create(:post, user: owner, visibility: 'public')
      expect(post.visible_to?(viewer)).to be false
    end

    it 'returns false when owner has blocked the viewer' do
      create(:block, blocker: owner, blocked: viewer)
      post = create(:post, user: owner, visibility: 'public')
      expect(post.visible_to?(viewer)).to be false
    end
  end

  describe '#liked_by?' do
    let(:user) { create(:user) }
    let(:post) { create(:post) }

    it 'returns true when user liked the post' do
      create(:like, user: user, post: post)
      expect(post.liked_by?(user)).to be true
    end

    it 'returns false when user has not liked the post' do
      expect(post.liked_by?(user)).to be false
    end
  end

  describe '#reposted_by?' do
    let(:user) { create(:user) }
    let(:post) { create(:post) }

    it 'returns true when user reposted the post' do
      create(:repost, user: user, original_post: post)
      expect(post.reposted_by?(user)).to be true
    end

    it 'returns false when user has not reposted' do
      expect(post.reposted_by?(user)).to be false
    end
  end

  describe '#soft_delete!' do
    it 'sets deleted_at and decrements posts count' do
      post = create(:post)
      user = post.user
      expect {
        post.soft_delete!
      }.to change { user.stat.reload.posts_count }.by(-1)
      expect(post.reload.deleted_at).to be_present
    end
  end

  describe '.find_by_short_code_or_id!' do
    let!(:post) { create(:post) }

    it 'finds by numeric id' do
      expect(Post.find_by_short_code_or_id!(post.id.to_s)).to eq(post)
    end

    it 'finds by short_code' do
      expect(Post.find_by_short_code_or_id!(post.short_code)).to eq(post)
    end

    it 'raises when not found' do
      expect { Post.find_by_short_code_or_id!('nonexistent') }.to raise_error(ActiveRecord::RecordNotFound)
    end
  end
end
