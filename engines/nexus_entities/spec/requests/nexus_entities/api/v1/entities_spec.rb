require 'rails_helper'

RSpec.describe 'NexusEntities::Api::V1::Entities', type: :request do
  let(:user) { create(:user) }
  let(:other_user) { create(:user) }

  let!(:public_entity) { create(:entity, owner: user) }
  let!(:private_entity) { create(:entity, :private_entity, owner: other_user) }

  describe 'GET /nexus/api/v1/entities' do
    it 'returns public entities for unauthenticated users' do
      get '/nexus/api/v1/entities'
      expect(response).to have_http_status(:ok)
      slugs = json_response['entities'].map { |e| e['slug'] }
      expect(slugs).to include(public_entity.slug)
      expect(slugs).not_to include(private_entity.slug)
    end

    it 'filters by entity type' do
      place = create(:entity, :place, owner: user)
      sign_in(user)
      get '/nexus/api/v1/entities', params: { type: 'place' }
      expect(response).to have_http_status(:ok)
      types = json_response['entities'].map { |e| e['entity_type'] }
      expect(types).to all(eq('place'))
    end

    it 'searches by name' do
      create(:entity, name: 'Unique Search Name', owner: user)
      sign_in(user)
      get '/nexus/api/v1/entities', params: { q: 'Unique Search' }
      expect(response).to have_http_status(:ok)
      expect(json_response['entities'].length).to eq(1)
    end
  end

  describe 'GET /nexus/api/v1/entities/:slug' do
    it 'returns public entity details' do
      get "/nexus/api/v1/entities/#{public_entity.slug}"
      expect(response).to have_http_status(:ok)
      expect(json_response['entity']['name']).to eq(public_entity.name)
    end

    it 'returns detailed fields for authenticated user' do
      sign_in(user)
      get "/nexus/api/v1/entities/#{public_entity.slug}"
      expect(response).to have_http_status(:ok)
      expect(json_response['entity']).to have_key('is_owner')
      expect(json_response['entity']).to have_key('metadata')
    end

    it 'denies access to private entity for non-members' do
      sign_in(user)
      get "/nexus/api/v1/entities/#{private_entity.slug}"
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'POST /nexus/api/v1/entities' do
    it 'creates a new entity' do
      sign_in(user)
      post '/nexus/api/v1/entities', params: {
        entity: {
          name: 'New Company',
          entity_type: 'company',
          description: 'A new company',
          visibility: 'public'
        }
      }
      expect(response).to have_http_status(:created)
      expect(json_response['entity']['name']).to eq('New Company')
    end

    it 'adds creator as owner member' do
      sign_in(user)
      post '/nexus/api/v1/entities', params: {
        entity: { name: 'Owned Co', entity_type: 'company', visibility: 'public' }
      }
      entity = NexusEntities::Entity.find_by(name: 'Owned Co')
      expect(entity.memberships.find_by(user: user).role).to eq('owner')
    end

    it 'returns errors for invalid entity' do
      sign_in(user)
      post '/nexus/api/v1/entities', params: {
        entity: { name: '', entity_type: 'invalid' }
      }
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'requires authentication' do
      post '/nexus/api/v1/entities', params: {
        entity: { name: 'Test', entity_type: 'company', visibility: 'public' }
      }
      expect(response).to have_http_status(:unauthorized)
    end
  end

  describe 'PATCH /nexus/api/v1/entities/:slug' do
    it 'updates entity for manager' do
      sign_in(user)
      patch "/nexus/api/v1/entities/#{public_entity.slug}", params: {
        entity: { description: 'Updated description' }
      }
      expect(response).to have_http_status(:ok)
      expect(json_response['entity']['description']).to eq('Updated description')
    end

    it 'denies update for non-manager' do
      sign_in(other_user)
      patch "/nexus/api/v1/entities/#{public_entity.slug}", params: {
        entity: { description: 'Hack attempt' }
      }
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'DELETE /nexus/api/v1/entities/:slug' do
    it 'allows owner to destroy entity' do
      sign_in(user)
      delete "/nexus/api/v1/entities/#{public_entity.slug}"
      expect(response).to have_http_status(:no_content)
      expect(NexusEntities::Entity.find_by(id: public_entity.id)).to be_nil
    end

    it 'denies destroy for non-owner' do
      sign_in(other_user)
      delete "/nexus/api/v1/entities/#{public_entity.slug}"
      expect(response).to have_http_status(:forbidden)
    end
  end
end
