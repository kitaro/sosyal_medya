require 'rails_helper'

RSpec.describe 'Api::V1::Followships', type: :request do
  let(:user) { create(:user) }

  before { sign_in(user) }

  describe 'POST /api/v1/users/:user_id/follow' do
    it 'follows a public user' do
      target = create(:user)
      post "/api/v1/users/#{target.id}/follow"
      expect(response).to have_http_status(:created)
      expect(json_response['status']).to eq('accepted')
    end

    it 'sends follow request to private user' do
      target = create(:user, :private_account)
      post "/api/v1/users/#{target.id}/follow"
      expect(response).to have_http_status(:created)
      expect(json_response['status']).to eq('pending')
    end

    it 'returns error when following self' do
      post "/api/v1/users/#{user.id}/follow"
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'returns error for duplicate follow' do
      target = create(:user)
      create(:followship, follower: user, followed: target)
      post "/api/v1/users/#{target.id}/follow"
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'returns not_found for inactive user' do
      deleted_user = create(:user, :deleted)
      post "/api/v1/users/#{deleted_user.id}/follow"
      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'DELETE /api/v1/users/:user_id/follow' do
    it 'unfollows a user' do
      target = create(:user)
      create(:followship, follower: user, followed: target)
      delete "/api/v1/users/#{target.id}/follow"
      expect(response).to have_http_status(:ok)
    end
  end

  describe 'GET /api/v1/follow_requests' do
    it 'returns pending follow requests' do
      requester = create(:user)
      create(:followship, follower: requester, followed: user, status: 'pending')

      get '/api/v1/follow_requests'
      expect(response).to have_http_status(:ok)
      expect(json_response['requests'].size).to eq(1)
    end
  end

  describe 'POST /api/v1/follow_requests/:id/accept' do
    it 'accepts a follow request' do
      requester = create(:user)
      followship = create(:followship, follower: requester, followed: user, status: 'pending')

      post "/api/v1/follow_requests/#{followship.id}/accept"
      expect(response).to have_http_status(:ok)
      expect(followship.reload.status).to eq('accepted')
    end
  end

  describe 'POST /api/v1/follow_requests/:id/reject' do
    it 'rejects a follow request' do
      requester = create(:user)
      followship = create(:followship, follower: requester, followed: user, status: 'pending')

      post "/api/v1/follow_requests/#{followship.id}/reject"
      expect(response).to have_http_status(:ok)
      expect(followship.reload.status).to eq('rejected')
    end
  end
end
