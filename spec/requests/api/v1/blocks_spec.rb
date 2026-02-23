require 'rails_helper'

RSpec.describe 'Api::V1::Blocks', type: :request do
  let(:user) { create(:user) }

  before { sign_in(user) }

  describe 'GET /api/v1/blocks' do
    it 'returns list of blocked users' do
      blocked1 = create(:user)
      blocked2 = create(:user)
      create(:block, blocker: user, blocked: blocked1)
      create(:block, blocker: user, blocked: blocked2)

      get '/api/v1/blocks'
      expect(response).to have_http_status(:ok)
      expect(json_response['blocked_users'].size).to eq(2)
    end

    it 'returns empty list when no blocks' do
      get '/api/v1/blocks'
      expect(response).to have_http_status(:ok)
      expect(json_response['blocked_users']).to be_empty
    end
  end

  describe 'POST /api/v1/users/:user_id/block' do
    it 'blocks a user' do
      target = create(:user)
      post "/api/v1/users/#{target.id}/block"
      expect(response).to have_http_status(:created)
      expect(user.blocked?(target)).to be true
    end

    it 'returns error when blocking self' do
      post "/api/v1/users/#{user.id}/block"
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'returns error on duplicate block' do
      target = create(:user)
      create(:block, blocker: user, blocked: target)
      post "/api/v1/users/#{target.id}/block"
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'removes mutual followships when blocking' do
      target = create(:user)
      create(:followship, follower: user, followed: target, status: 'accepted')
      create(:followship, follower: target, followed: user, status: 'accepted')

      post "/api/v1/users/#{target.id}/block"
      expect(Followship.where(follower: user, followed: target)).to be_empty
      expect(Followship.where(follower: target, followed: user)).to be_empty
    end
  end

  describe 'DELETE /api/v1/users/:user_id/block' do
    it 'unblocks a user' do
      target = create(:user)
      create(:block, blocker: user, blocked: target)
      delete "/api/v1/users/#{target.id}/block"
      expect(response).to have_http_status(:ok)
      expect(user.blocked?(target)).to be false
    end

    it 'returns error when block not found' do
      target = create(:user)
      delete "/api/v1/users/#{target.id}/block"
      expect(response).to have_http_status(:unprocessable_entity)
    end
  end
end
