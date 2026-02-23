require 'rails_helper'

RSpec.describe Like, type: :model do
  describe 'associations' do
    it { is_expected.to belong_to(:user) }
    it { is_expected.to belong_to(:post) }
  end

  describe 'validations' do
    it 'enforces uniqueness of user_id scoped to post_id' do
      like = create(:like)
      duplicate = build(:like, user: like.user, post: like.post)
      expect(duplicate).not_to be_valid
    end
  end

  describe 'counter cache' do
    it 'increments post likes_count on create' do
      post = create(:post)
      expect {
        create(:like, post: post)
      }.to change { post.reload.likes_count }.by(1)
    end

    it 'decrements post likes_count on destroy' do
      like = create(:like)
      post = like.post
      expect {
        like.destroy!
      }.to change { post.reload.likes_count }.by(-1)
    end
  end

  describe 'user stat countable' do
    it 'increments likes_received_count for post owner' do
      post = create(:post)
      expect {
        create(:like, post: post)
      }.to change { post.user.stat.reload.likes_received_count }.by(1)
    end
  end
end
