require 'rails_helper'

RSpec.describe 'Api::V1::Sessions', type: :request do
  describe 'POST /api/v1/login' do
    let!(:user) { create(:user, email: 'test@example.com', password: 'Password1', password_confirmation: 'Password1') }

    it 'returns success with valid credentials' do
      post '/api/v1/login', params: { email: 'test@example.com', password: 'Password1' }
      expect(response).to have_http_status(:ok)
      expect(json_response['user']['email']).to eq('test@example.com')
    end

    it 'returns unauthorized with wrong password' do
      post '/api/v1/login', params: { email: 'test@example.com', password: 'WrongPass1' }
      expect(response).to have_http_status(:unauthorized)
    end

    it 'returns unauthorized for non-existent email' do
      post '/api/v1/login', params: { email: 'nope@example.com', password: 'Password1' }
      expect(response).to have_http_status(:unauthorized)
    end

    it 'returns forbidden for unverified user' do
      user.update_columns(email_verified: false)
      post '/api/v1/login', params: { email: 'test@example.com', password: 'Password1' }
      expect(response).to have_http_status(:forbidden)
      expect(json_response['reason']).to eq('email_not_verified')
    end

    it 'returns forbidden for deleted account' do
      user.update_columns(account_status: 'deleted')
      post '/api/v1/login', params: { email: 'test@example.com', password: 'Password1' }
      expect(response).to have_http_status(:forbidden)
      expect(json_response['reason']).to eq('account_deleted')
    end

    it 'allows suspended user to login with warning message' do
      user.update_columns(account_status: 'suspended', suspended_until: 7.days.from_now)
      post '/api/v1/login', params: { email: 'test@example.com', password: 'Password1' }
      expect(response).to have_http_status(:ok)
      expect(json_response['user']['account_status']).to eq('suspended')
    end

    it 'auto-reactivates expired suspension on login' do
      user.update_columns(account_status: 'suspended', suspended_until: 1.day.ago)
      post '/api/v1/login', params: { email: 'test@example.com', password: 'Password1' }
      expect(response).to have_http_status(:ok)
      expect(user.reload.account_status).to eq('active')
    end
  end

  describe 'DELETE /api/v1/logout' do
    let(:user) { create(:user) }

    it 'logs out the user' do
      sign_in(user)
      delete '/api/v1/logout'
      expect(response).to have_http_status(:ok)
    end
  end

  describe 'GET /api/v1/me' do
    it 'returns current user data when authenticated' do
      user = create(:user)
      sign_in(user)
      get '/api/v1/me'
      expect(response).to have_http_status(:ok)
      expect(json_response['user']['id']).to eq(user.id)
    end

    it 'returns unauthorized when not authenticated' do
      get '/api/v1/me'
      expect(response).to have_http_status(:unauthorized)
    end
  end
end
