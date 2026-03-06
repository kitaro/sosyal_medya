require 'rails_helper'

RSpec.describe 'NexusEntities::Api::V1::EntityConnections', type: :request do
  let(:owner) { create(:user) }
  let(:entity) { create(:entity, owner: owner) }
  let(:target) { create(:entity, owner: owner) }

  before do
    create(:entity_membership, entity: entity, user: owner, role: 'owner')
  end

  describe 'GET /nexus/api/v1/entities/:slug/connections' do
    it 'returns entity connections' do
      create(:entity_connection, source_entity: entity, target_entity: target, connection_type: 'part_of')
      sign_in(owner)
      get "/nexus/api/v1/entities/#{entity.slug}/connections"
      expect(response).to have_http_status(:ok)
      expect(json_response['connections'].length).to eq(1)
      expect(json_response['connections'].first['connection_type']).to eq('part_of')
    end
  end

  describe 'POST /nexus/api/v1/entities/:slug/connections' do
    it 'creates a connection when managed by owner' do
      sign_in(owner)
      post "/nexus/api/v1/entities/#{entity.slug}/connections", params: {
        target_entity_id: target.id,
        connection_type: 'partnered_with'
      }
      expect(response).to have_http_status(:created)
      expect(json_response['connection']['connection_type']).to eq('partnered_with')
    end

    it 'prevents self-referencing connections' do
      sign_in(owner)
      post "/nexus/api/v1/entities/#{entity.slug}/connections", params: {
        target_entity_id: entity.id,
        connection_type: 'part_of'
      }
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'denies non-managers' do
      other = create(:user)
      sign_in(other)
      post "/nexus/api/v1/entities/#{entity.slug}/connections", params: {
        target_entity_id: target.id,
        connection_type: 'part_of'
      }
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'DELETE /nexus/api/v1/entities/:slug/connections/:id' do
    it 'removes a connection' do
      conn = create(:entity_connection, source_entity: entity, target_entity: target)
      sign_in(owner)
      delete "/nexus/api/v1/entities/#{entity.slug}/connections/#{conn.id}"
      expect(response).to have_http_status(:no_content)
      expect(NexusEntities::EntityConnection.find_by(id: conn.id)).to be_nil
    end
  end
end
