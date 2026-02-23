require 'rails_helper'

RSpec.describe 'Api::V1::Comments', type: :request do
  let(:user) { create(:user) }
  let(:post_record) { create(:post) }

  before { sign_in(user) }

  describe 'GET /api/v1/posts/:post_id/comments' do
    it 'returns comments for a post' do
      create_list(:comment, 3, post: post_record)
      get "/api/v1/posts/#{post_record.id}/comments"
      expect(response).to have_http_status(:ok)
      expect(json_response['comments'].size).to eq(3)
    end

    it 'excludes comments from blocked users' do
      blocked = create(:user)
      create(:block, blocker: user, blocked: blocked)
      create(:comment, post: post_record, user: blocked)
      create(:comment, post: post_record)

      get "/api/v1/posts/#{post_record.id}/comments"
      expect(json_response['comments'].size).to eq(1)
    end

    it 'excludes comments from deleted users' do
      deleted_user = create(:user, :deleted)
      create(:comment, post: post_record, user: deleted_user)
      create(:comment, post: post_record)

      get "/api/v1/posts/#{post_record.id}/comments"
      expect(json_response['comments'].size).to eq(1)
    end
  end

  describe 'POST /api/v1/posts/:post_id/comments' do
    it 'creates a comment with valid content' do
      post "/api/v1/posts/#{post_record.id}/comments", params: { comment: { content: 'Great post!' } }
      expect(response).to have_http_status(:created)
      expect(json_response['comment']['content']).to eq('Great post!')
    end

    it 'returns error with empty content' do
      post "/api/v1/posts/#{post_record.id}/comments", params: { comment: { content: '' } }
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'returns error with too long content' do
      post "/api/v1/posts/#{post_record.id}/comments", params: { comment: { content: 'a' * 1001 } }
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'enqueues notification job' do
      expect {
        post "/api/v1/posts/#{post_record.id}/comments", params: { comment: { content: 'Nice!' } }
      }.to have_enqueued_job(NotifyJob)
    end
  end

  describe 'PATCH /api/v1/comments/:id' do
    it 'updates own comment' do
      comment = create(:comment, user: user, post: post_record)
      patch "/api/v1/comments/#{comment.id}", params: { comment: { content: 'Updated comment' } }
      expect(response).to have_http_status(:ok)
      expect(json_response['comment']['content']).to eq('Updated comment')
    end

    it 'returns forbidden when updating another users comment' do
      comment = create(:comment, post: post_record)
      patch "/api/v1/comments/#{comment.id}", params: { comment: { content: 'Hacked!' } }
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'DELETE /api/v1/comments/:id' do
    it 'deletes own comment' do
      comment = create(:comment, user: user, post: post_record)
      delete "/api/v1/comments/#{comment.id}"
      expect(response).to have_http_status(:ok)
    end

    it 'allows post owner to delete comment' do
      my_post = create(:post, user: user)
      comment = create(:comment, post: my_post)
      delete "/api/v1/comments/#{comment.id}"
      expect(response).to have_http_status(:ok)
    end

    it 'allows admin to delete any comment' do
      admin = create(:user, :admin)
      sign_in(admin)
      comment = create(:comment, post: post_record)
      delete "/api/v1/comments/#{comment.id}"
      expect(response).to have_http_status(:ok)
    end

    it 'returns forbidden for random user' do
      comment = create(:comment, post: post_record)
      delete "/api/v1/comments/#{comment.id}"
      expect(response).to have_http_status(:forbidden)
    end
  end
end
