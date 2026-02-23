require 'rails_helper'
require 'ostruct'

RSpec.describe 'Api::V1::Posts', type: :request do
  let(:user) { create(:user) }
  let(:category) { create(:category) }

  before do
    allow(ContentModerationService).to receive(:quick_check).and_return(
      OpenStruct.new(flagged?: false)
    )
  end

  describe 'GET /api/v1/posts' do
    it 'returns public posts for unauthenticated users' do
      create_list(:post, 3, visibility: 'public')
      get '/api/v1/posts'
      expect(response).to have_http_status(:ok)
      expect(json_response['posts'].size).to eq(3)
    end

    it 'excludes private posts from public feed' do
      create(:post, visibility: 'public')
      create(:post, visibility: 'private')
      get '/api/v1/posts'
      expect(json_response['posts'].size).to eq(1)
    end

    it 'excludes posts from deleted users' do
      deleted_user = create(:user, :deleted)
      create(:post, user: deleted_user, visibility: 'public')
      create(:post, visibility: 'public')
      get '/api/v1/posts'
      expect(json_response['posts'].size).to eq(1)
    end
  end

  describe 'GET /api/v1/posts/:id' do
    it 'returns public post for anyone' do
      post = create(:post, visibility: 'public')
      get "/api/v1/posts/#{post.id}"
      expect(response).to have_http_status(:ok)
      expect(json_response['post']['id']).to eq(post.id)
    end

    it 'returns forbidden for private post to non-owner' do
      sign_in(user)
      other = create(:user)
      post = create(:post, user: other, visibility: 'private')
      get "/api/v1/posts/#{post.id}"
      expect(response).to have_http_status(:forbidden)
    end

    it 'returns post for owner regardless of visibility' do
      sign_in(user)
      post = create(:post, user: user, visibility: 'private')
      get "/api/v1/posts/#{post.id}"
      expect(response).to have_http_status(:ok)
    end

    it 'returns forbidden when viewer has blocked post owner' do
      sign_in(user)
      other = create(:user)
      create(:block, blocker: user, blocked: other)
      post = create(:post, user: other, visibility: 'public')
      get "/api/v1/posts/#{post.id}"
      expect(response).to have_http_status(:forbidden)
    end

    it 'returns not_found for post by deleted user' do
      deleted_user = create(:user, :deleted)
      post = create(:post, user: deleted_user, visibility: 'public')
      get "/api/v1/posts/#{post.id}"
      expect(response).to have_http_status(:not_found)
    end

    it 'finds post by short_code' do
      post = create(:post, visibility: 'public')
      get "/api/v1/posts/#{post.short_code}"
      expect(response).to have_http_status(:ok)
    end
  end

  describe 'POST /api/v1/posts' do
    before { sign_in(user) }

    it 'creates a post with valid params' do
      post '/api/v1/posts', params: { post: { content: 'Hello world!', primary_category_id: category.id } }
      expect(response).to have_http_status(:created)
      expect(json_response['post']['content']).to eq('Hello world!')
    end

    it 'rejects content that fails moderation' do
      allow(ContentModerationService).to receive(:quick_check).and_return(
        OpenStruct.new(flagged?: true, reason: 'hate_speech')
      )
      post '/api/v1/posts', params: { post: { content: 'bad content', primary_category_id: category.id } }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(json_response['error']).to eq('content_moderated')
    end

    it 'returns unauthorized when not authenticated' do
      reset_session_cookies
      post '/api/v1/posts', params: { post: { content: 'test' } }
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe 'PATCH /api/v1/posts/:id' do
    before { sign_in(user) }

    it 'updates own post' do
      my_post = create(:post, user: user)
      patch "/api/v1/posts/#{my_post.id}", params: { post: { content: 'Updated!' } }
      expect(response).to have_http_status(:ok)
      expect(json_response['post']['content']).to eq('Updated!')
    end

    it 'returns forbidden when updating another users post' do
      other_post = create(:post)
      patch "/api/v1/posts/#{other_post.id}", params: { post: { content: 'Hacked!' } }
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'DELETE /api/v1/posts/:id' do
    before { sign_in(user) }

    it 'soft-deletes own post' do
      my_post = create(:post, user: user)
      delete "/api/v1/posts/#{my_post.id}"
      expect(response).to have_http_status(:ok)
      expect(Post.with_deleted.find(my_post.id).deleted_at).to be_present
    end

    it 'allows admin to delete any post' do
      admin = create(:user, :admin)
      sign_in(admin)
      other_post = create(:post)
      delete "/api/v1/posts/#{other_post.id}"
      expect(response).to have_http_status(:ok)
    end

    it 'returns forbidden when non-owner tries to delete' do
      other_post = create(:post)
      delete "/api/v1/posts/#{other_post.id}"
      expect(response).to have_http_status(:forbidden)
    end
  end

  private

  def reset_session_cookies
    # Clear the session to simulate unauthenticated state
    delete '/api/v1/logout'
  end
end
