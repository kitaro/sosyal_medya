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

    it 'returns profile fields matching DB schema' do
      user = create(:user)
      user.profile.update!(full_name: 'Test User', bio: 'Hello', city: 'Istanbul', country: 'TR', birth_date: '1990-01-01')
      sign_in(user)
      get '/api/v1/me'

      profile = json_response['user']['profile']
      expect(profile).to have_key('city')
      expect(profile).to have_key('country')
      expect(profile).to have_key('birth_date')
      expect(profile).to have_key('cover_photo_url')
      expect(profile).not_to have_key('location')
      expect(profile).not_to have_key('date_of_birth')
      expect(profile).not_to have_key('phone_number')
      expect(profile['city']).to eq('Istanbul')
      expect(profile['birth_date']).to eq('1990-01-01')
    end

    it 'returns preference fields matching DB schema' do
      user = create(:user)
      user.preference.update!(locale: 'tr', profile_visibility: 'private', allow_dms_from: 'following')
      sign_in(user)
      get '/api/v1/me'

      prefs = json_response['user']['preferences']
      expect(prefs).to have_key('locale')
      expect(prefs).to have_key('profile_visibility')
      expect(prefs).to have_key('allow_dms_from')
      expect(prefs).to have_key('notification_settings')
      expect(prefs).not_to have_key('language')
      expect(prefs).not_to have_key('private_account')
      expect(prefs).not_to have_key('dm_permission')
      expect(prefs).not_to have_key('notification_preferences')
      expect(prefs['locale']).to eq('tr')
      expect(prefs['profile_visibility']).to eq('private')
    end

    it 'returns unauthorized when not authenticated' do
      get '/api/v1/me'
      expect(response).to have_http_status(:unauthorized)
    end
  end
end
