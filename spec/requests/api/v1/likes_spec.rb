require 'rails_helper'

RSpec.describe 'Api::V1::Likes', type: :request do
  let(:user) { create(:user) }

  before { sign_in(user) }

  describe 'POST /api/v1/posts/:id/like' do
    it 'likes a post' do
      post_record = create(:post)
      post "/api/v1/posts/#{post_record.id}/like"
      expect(response).to have_http_status(:created)
      expect(json_response['likes_count']).to be >= 1
    end

    it 'returns error on duplicate like' do
      post_record = create(:post)
      create(:like, user: user, post: post_record)
      post "/api/v1/posts/#{post_record.id}/like"
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'returns not_found for post by deleted user' do
      deleted_user = create(:user, :deleted)
      post_record = create(:post, user: deleted_user)
      post "/api/v1/posts/#{post_record.id}/like"
      expect(response).to have_http_status(:not_found)
    end

    it 'enqueues notification job' do
      post_record = create(:post)
      expect {
        post "/api/v1/posts/#{post_record.id}/like"
      }.to have_enqueued_job(NotifyJob)
    end
  end

  describe 'DELETE /api/v1/posts/:id/like' do
    it 'unlikes a post' do
      post_record = create(:post)
      create(:like, user: user, post: post_record)
      delete "/api/v1/posts/#{post_record.id}/like"
      expect(response).to have_http_status(:ok)
    end

    it 'returns not_found when like does not exist' do
      post_record = create(:post)
      delete "/api/v1/posts/#{post_record.id}/like"
      expect(response).to have_http_status(:not_found)
    end
  end
end
