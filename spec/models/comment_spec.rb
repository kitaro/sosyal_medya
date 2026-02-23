require 'rails_helper'

RSpec.describe Comment, type: :model do
  describe 'associations' do
    it { is_expected.to belong_to(:user) }
    it { is_expected.to belong_to(:post) }
    it { is_expected.to have_many(:reports) }
  end

  describe 'validations' do
    it { is_expected.to validate_presence_of(:content) }
    it { is_expected.to validate_length_of(:content).is_at_least(1).is_at_most(1000) }
  end

  describe 'counter cache' do
    it 'increments post comments_count on create' do
      post = create(:post)
      expect {
        create(:comment, post: post)
      }.to change { post.reload.comments_count }.by(1)
    end

    it 'decrements post comments_count on destroy' do
      comment = create(:comment)
      post = comment.post
      expect {
        comment.destroy!
      }.to change { post.reload.comments_count }.by(-1)
    end
  end

  describe 'user stat countable' do
    it 'increments comments_received_count for post owner' do
      post = create(:post)
      expect {
        create(:comment, post: post)
      }.to change { post.user.stat.reload.comments_received_count }.by(1)
    end
  end
end
