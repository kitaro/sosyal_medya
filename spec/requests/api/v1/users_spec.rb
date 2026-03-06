require 'rails_helper'

RSpec.describe 'Api::V1::Users', type: :request do
  describe 'POST /api/v1/users (registration)' do
    it 'creates a new user with valid data' do
      post '/api/v1/users', params: { user: { username: 'newuser', email: 'new@example.com', password: 'Password1', password_confirmation: 'Password1' } }
      expect(response).to have_http_status(:created)
      expect(json_response['user']['username']).to eq('newuser')
    end

    it 'returns errors with invalid data' do
      post '/api/v1/users', params: { user: { username: '', email: 'bad', password: '1' } }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(json_response).to have_key('errors')
    end
  end

  describe 'GET /api/v1/users/:id' do
    let(:user) { create(:user) }

    it 'returns user profile by username' do
      get "/api/v1/users/#{user.username}"
      expect(response).to have_http_status(:ok)
      expect(json_response['user']['username']).to eq(user.username)
    end

    it 'returns limited info for suspended user' do
      user.update_columns(account_status: 'suspended')
      get "/api/v1/users/#{user.username}"
      expect(response).to have_http_status(:ok)
      expect(json_response['is_suspended']).to be true
    end

    it 'returns not found for deleted user' do
      user.update_columns(account_status: 'deleted')
      get "/api/v1/users/#{user.username}"
      expect(response).to have_http_status(:not_found)
    end
  end

  describe 'PATCH /api/v1/users/:id' do
    let(:user) { create(:user) }

    it 'updates profile when authenticated as owner' do
      sign_in(user)
      patch "/api/v1/users/#{user.id}", params: { profile: { full_name: 'Updated Name', bio: 'New bio' } }
      expect(response).to have_http_status(:ok)
      expect(user.profile.reload.full_name).to eq('Updated Name')
    end

    it 'returns unauthorized when not authenticated' do
      patch "/api/v1/users/#{user.id}", params: { profile: { full_name: 'Hacker' } }
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe 'GET /api/v1/users/check_username' do
    it 'returns available for unused username' do
      get '/api/v1/users/check_username', params: { username: 'available_user' }
      expect(response).to have_http_status(:ok)
      expect(json_response['available']).to be true
    end

    it 'returns unavailable for taken username' do
      create(:user, username: 'taken_user')
      get '/api/v1/users/check_username', params: { username: 'taken_user' }
      expect(json_response['available']).to be false
      expect(json_response['reason']).to eq('taken')
    end

    it 'returns unavailable for short username' do
      get '/api/v1/users/check_username', params: { username: 'ab' }
      expect(json_response['available']).to be false
      expect(json_response['reason']).to eq('length')
    end
  end

  describe 'GET /api/v1/users/check_email' do
    it 'returns available for unused email' do
      get '/api/v1/users/check_email', params: { email: 'free@example.com' }
      expect(json_response['available']).to be true
    end

    it 'returns unavailable for taken email' do
      create(:user, email: 'used@example.com')
      get '/api/v1/users/check_email', params: { email: 'used@example.com' }
      expect(json_response['available']).to be false
    end
  end

  describe 'GET /api/v1/users/:id/followers' do
    let(:user) { create(:user) }
    let(:follower) { create(:user) }

    it 'returns followers list' do
      Followship.create!(follower: follower, followed: user, status: 'accepted')
      user.stat.update!(followers_count: 1)
      sign_in(user)
      get "/api/v1/users/#{user.username}/followers"
      expect(response).to have_http_status(:ok)
      expect(json_response['followers'].length).to eq(1)
    end
  end

  describe 'GET /api/v1/users/:id/posts' do
    let(:user) { create(:user) }

    it 'returns user posts' do
      create(:post, user: user)
      get "/api/v1/users/#{user.username}/posts"
      expect(response).to have_http_status(:ok)
      expect(json_response['posts']).to be_an(Array)
    end
  end
end
