require 'rails_helper'

RSpec.describe CommentPolicy, type: :policy do
  let(:comment_owner) { create(:user) }
  let(:post_owner) { create(:user) }
  let(:admin) { create(:user, :admin) }
  let(:random_user) { create(:user) }
  let(:post) { create(:post, user: post_owner) }
  let(:comment) { create(:comment, user: comment_owner, post: post) }

  describe '#update?' do
    it 'allows the comment owner' do
      policy = CommentPolicy.new(comment_owner, comment)
      expect(policy.update?).to be true
    end

    it 'denies non-owner' do
      policy = CommentPolicy.new(random_user, comment)
      expect(policy.update?).to be false
    end
  end

  describe '#destroy?' do
    it 'allows the comment owner' do
      policy = CommentPolicy.new(comment_owner, comment)
      expect(policy.destroy?).to be true
    end

    it 'allows the post owner' do
      policy = CommentPolicy.new(post_owner, comment)
      expect(policy.destroy?).to be true
    end

    it 'allows admin' do
      policy = CommentPolicy.new(admin, comment)
      expect(policy.destroy?).to be true
    end

    it 'denies random user' do
      policy = CommentPolicy.new(random_user, comment)
      expect(policy.destroy?).to be false
    end
  end
end
