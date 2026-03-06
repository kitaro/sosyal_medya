require 'rails_helper'

RSpec.describe 'Api::V1::Categories', type: :request do
  let(:user) { create(:user) }

  describe 'GET /api/v1/categories' do
    it 'returns categories list (public, no auth needed)' do
      create_list(:category, 3)
      get '/api/v1/categories'
      expect(response).to have_http_status(:ok)
      expect(json_response['categories'].length).to eq(3)
    end
  end

  describe 'GET /api/v1/categories/system' do
    it 'returns system categories' do
      create(:category, name: 'System Cat', user: nil)
      get '/api/v1/categories/system'
      expect(response).to have_http_status(:ok)
      expect(json_response['categories']).to be_an(Array)
    end
  end

  describe 'GET /api/v1/categories/my' do
    it 'returns user categories when authenticated' do
      sign_in(user)
      get '/api/v1/categories/my'
      expect(response).to have_http_status(:ok)
      expect(json_response).to have_key('system_categories')
      expect(json_response).to have_key('user_categories')
    end
  end

  describe 'GET /api/v1/categories/:id' do
    it 'returns category by slug' do
      category = create(:category)
      get "/api/v1/categories/#{category.slug}"
      expect(response).to have_http_status(:ok)
      expect(json_response['category']['name']).to eq(category.name)
    end
  end

  describe 'POST /api/v1/categories' do
    it 'creates a user category' do
      sign_in(user)
      post '/api/v1/categories', params: { category: { name: 'My Category', is_public: true } }
      expect(response).to have_http_status(:created)
      expect(json_response['category']['name']).to eq('My Category')
    end

    it 'returns unauthorized when not authenticated' do
      post '/api/v1/categories', params: { category: { name: 'Test' } }
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe 'DELETE /api/v1/categories/:id' do
    it 'deletes own category' do
      category = create(:category, :user_owned, user: user)
      sign_in(user)
      delete "/api/v1/categories/#{category.id}"
      expect(response).to have_http_status(:ok)
    end
  end
end
