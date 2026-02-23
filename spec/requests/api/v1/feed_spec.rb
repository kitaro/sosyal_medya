require 'rails_helper'

RSpec.describe 'Api::V1::Feed', type: :request do
  let(:user) { create(:user) }

  before { sign_in(user) }

  describe 'GET /api/v1/feed/following' do
    it 'returns posts from followed users' do
      followed = create(:user)
      create(:followship, follower: user, followed: followed, status: 'accepted')
      create(:post, user: followed, visibility: 'public')

      get '/api/v1/feed/following'
      expect(response).to have_http_status(:ok)
      expect(json_response['posts'].size).to eq(1)
    end

    it 'includes followers-only posts from followed users' do
      followed = create(:user)
      create(:followship, follower: user, followed: followed, status: 'accepted')
      create(:post, user: followed, visibility: 'followers')

      get '/api/v1/feed/following'
      expect(json_response['posts'].size).to eq(1)
    end

    it 'excludes private posts' do
      followed = create(:user)
      create(:followship, follower: user, followed: followed, status: 'accepted')
      create(:post, user: followed, visibility: 'private')

      get '/api/v1/feed/following'
      expect(json_response['posts'].size).to eq(0)
    end

    it 'returns empty when not following anyone' do
      get '/api/v1/feed/following'
      expect(json_response['posts']).to be_empty
    end
  end

  describe 'GET /api/v1/feed/discover' do
    it 'returns public posts from non-followed users' do
      other = create(:user)
      create(:post, user: other, visibility: 'public')

      get '/api/v1/feed/discover'
      expect(response).to have_http_status(:ok)
      expect(json_response['posts'].size).to eq(1)
    end

    it 'excludes own posts' do
      create(:post, user: user, visibility: 'public')

      get '/api/v1/feed/discover'
      expect(json_response['posts'].size).to eq(0)
    end

    it 'excludes posts from followed users' do
      followed = create(:user)
      create(:followship, follower: user, followed: followed, status: 'accepted')
      create(:post, user: followed, visibility: 'public')

      get '/api/v1/feed/discover'
      expect(json_response['posts'].size).to eq(0)
    end
  end
end
