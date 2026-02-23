require 'rails_helper'

RSpec.describe 'Api::V1::Reports', type: :request do
  let(:user) { create(:user) }

  before { sign_in(user) }

  describe 'POST /api/v1/reports' do
    it 'reports a post' do
      target_post = create(:post)
      post '/api/v1/reports', params: { reportable_type: 'Post', reportable_id: target_post.id, reason: 'spam' }
      expect(response).to have_http_status(:created)
    end

    it 'reports a comment' do
      comment = create(:comment)
      post '/api/v1/reports', params: { reportable_type: 'Comment', reportable_id: comment.id, reason: 'harassment' }
      expect(response).to have_http_status(:created)
    end

    it 'reports a user' do
      target_user = create(:user)
      post '/api/v1/reports', params: { reportable_type: 'User', reportable_id: target_user.id, reason: 'hate_speech' }
      expect(response).to have_http_status(:created)
    end

    it 'returns error for invalid reportable type' do
      post '/api/v1/reports', params: { reportable_type: 'InvalidType', reportable_id: 1, reason: 'spam' }
      expect(response).to have_http_status(:bad_request)
    end

    it 'returns error for invalid reason' do
      target_post = create(:post)
      post '/api/v1/reports', params: { reportable_type: 'Post', reportable_id: target_post.id, reason: 'invalid_reason' }
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'returns error for duplicate report' do
      target_post = create(:post)
      create(:report, reporter: user, reportable: target_post, reason: 'spam')
      post '/api/v1/reports', params: { reportable_type: 'Post', reportable_id: target_post.id, reason: 'spam' }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(json_response['error']).to eq('already_reported')
    end

    it 'truncates description to 500 chars' do
      target_post = create(:post)
      long_description = 'a' * 600
      post '/api/v1/reports', params: {
        reportable_type: 'Post', reportable_id: target_post.id,
        reason: 'spam', description: long_description
      }
      expect(response).to have_http_status(:created)
      expect(Report.last.description.length).to be <= 500
    end
  end
end
