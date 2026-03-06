require 'rails_helper'

RSpec.describe 'Api::V1::Preferences', type: :request do
  let(:user) { create(:user) }

  describe 'GET /api/v1/preferences' do
    it 'returns current user preferences' do
      sign_in(user)
      get '/api/v1/preferences'
      expect(response).to have_http_status(:ok)
      expect(json_response).to have_key('preferences')
    end

    it 'returns unauthorized when not authenticated' do
      get '/api/v1/preferences'
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe 'PATCH /api/v1/preferences' do
    it 'updates theme preference' do
      sign_in(user)
      patch '/api/v1/preferences', params: { preferences: { theme: 'dark' } }
      expect(response).to have_http_status(:ok)
      expect(user.preference.reload.theme).to eq('dark')
    end

    it 'updates locale preference' do
      sign_in(user)
      patch '/api/v1/preferences', params: { preferences: { locale: 'tr' } }
      expect(response).to have_http_status(:ok)
      expect(user.preference.reload.locale).to eq('tr')
    end

    it 'updates profile_visibility' do
      sign_in(user)
      patch '/api/v1/preferences', params: { preferences: { profile_visibility: 'private' } }
      expect(response).to have_http_status(:ok)
      expect(user.preference.reload.profile_visibility).to eq('private')
    end

    it 'merges notification_settings without overwriting existing' do
      user.preference.update!(notification_settings: { 'likes' => true, 'comments' => true })
      sign_in(user)
      patch '/api/v1/preferences', params: { preferences: { notification_settings: { follows: true } } }
      expect(response).to have_http_status(:ok)
      settings = user.preference.reload.notification_settings
      expect(settings['likes']).to be true
      expect(settings['follows']).to be_truthy
    end
  end
end
