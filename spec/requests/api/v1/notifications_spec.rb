require 'rails_helper'

RSpec.describe 'Api::V1::Notifications', type: :request do
  let(:user) { create(:user) }
  let(:actor) { create(:user) }

  describe 'GET /api/v1/notifications' do
    it 'returns notifications for authenticated user' do
      create(:notification, recipient: user, actor: actor)
      sign_in(user)
      get '/api/v1/notifications'
      expect(response).to have_http_status(:ok)
      expect(json_response['notifications']).to be_an(Array)
      expect(json_response).to have_key('unread_count')
    end

    it 'returns unauthorized when not authenticated' do
      get '/api/v1/notifications'
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe 'POST /api/v1/notifications/:id/read' do
    it 'marks notification as read' do
      notification = create(:notification, recipient: user, actor: actor)
      sign_in(user)
      post "/api/v1/notifications/#{notification.id}/read"
      expect(response).to have_http_status(:ok)
      expect(notification.reload.read_at).not_to be_nil
    end
  end

  describe 'POST /api/v1/notifications/read_all' do
    it 'marks all notifications as read' do
      create_list(:notification, 3, recipient: user, actor: actor)
      sign_in(user)
      post '/api/v1/notifications/read_all'
      expect(response).to have_http_status(:ok)
      expect(user.notifications_received.unread.count).to eq(0)
    end
  end

  describe 'GET /api/v1/notifications/unread_count' do
    it 'returns unread count' do
      create(:notification, recipient: user, actor: actor)
      sign_in(user)
      get '/api/v1/notifications/unread_count'
      expect(response).to have_http_status(:ok)
      expect(json_response).to have_key('unread_count')
    end
  end
end
