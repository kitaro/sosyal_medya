require 'rails_helper'

RSpec.describe PostPolicy, type: :policy do
  let(:owner) { create(:user) }
  let(:other_user) { create(:user) }
  let(:admin) { create(:user, :admin) }
  let(:post) { create(:post, user: owner) }

  describe '#update?' do
    it 'allows the owner' do
      policy = PostPolicy.new(owner, post)
      expect(policy.update?).to be true
    end

    it 'denies non-owner' do
      policy = PostPolicy.new(other_user, post)
      expect(policy.update?).to be false
    end
  end

  describe '#destroy?' do
    it 'allows the owner' do
      policy = PostPolicy.new(owner, post)
      expect(policy.destroy?).to be true
    end

    it 'allows admin' do
      policy = PostPolicy.new(admin, post)
      expect(policy.destroy?).to be true
    end

    it 'denies non-owner non-admin' do
      policy = PostPolicy.new(other_user, post)
      expect(policy.destroy?).to be false
    end
  end

  describe '#show?' do
    it 'allows when post is visible to user' do
      public_post = create(:post, user: owner, visibility: 'public')
      policy = PostPolicy.new(other_user, public_post)
      expect(policy.show?).to be true
    end
  end
end
