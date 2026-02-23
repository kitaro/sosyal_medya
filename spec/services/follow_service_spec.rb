require 'rails_helper'

RSpec.describe FollowService do
  describe '.follow' do
    let(:follower) { create(:user) }
    let(:public_user) { create(:user) }
    let(:private_user) { create(:user, :private_account) }

    it 'creates accepted followship for public user' do
      result = FollowService.follow(follower: follower, followed: public_user)
      expect(result.success?).to be true
      expect(result.followship.status).to eq('accepted')
    end

    it 'creates pending followship for private user' do
      result = FollowService.follow(follower: follower, followed: private_user)
      expect(result.success?).to be true
      expect(result.followship.status).to eq('pending')
    end

    it 'enqueues notification job' do
      expect {
        FollowService.follow(follower: follower, followed: public_user)
      }.to have_enqueued_job(NotifyJob)
    end

    it 'returns error when following self' do
      result = FollowService.follow(follower: follower, followed: follower)
      expect(result.success?).to be false
      expect(result.error).to eq('Cannot follow yourself')
    end

    it 'returns error on duplicate follow' do
      FollowService.follow(follower: follower, followed: public_user)
      result = FollowService.follow(follower: follower, followed: public_user)
      expect(result.success?).to be false
    end
  end

  describe '.unfollow' do
    let(:follower) { create(:user) }
    let(:followed) { create(:user) }

    it 'destroys followship' do
      create(:followship, follower: follower, followed: followed, status: 'accepted')
      result = FollowService.unfollow(follower: follower, followed: followed)
      expect(result.success?).to be true
      expect(Followship.where(follower: follower, followed: followed)).to be_empty
    end
  end

  describe '.accept' do
    let(:followed) { create(:user) }
    let(:followship) { create(:followship, :pending, followed: followed) }

    it 'changes status to accepted' do
      result = FollowService.accept(followship: followship, current_user: followed)
      expect(result.success?).to be true
      expect(followship.reload.status).to eq('accepted')
    end

    it 'enqueues follow_accepted notification' do
      expect {
        FollowService.accept(followship: followship, current_user: followed)
      }.to have_enqueued_job(NotifyJob)
    end
  end

  describe '.reject' do
    let(:followship) { create(:followship, :pending) }

    it 'changes status to rejected' do
      result = FollowService.reject(followship: followship)
      expect(result.success?).to be true
      expect(followship.reload.status).to eq('rejected')
    end
  end
end
