require 'rails_helper'

RSpec.describe 'NexusEntities::Api::V1::EntityMembers', type: :request do
  let(:owner) { create(:user) }
  let(:member_user) { create(:user) }
  let(:entity) { create(:entity, owner: owner) }

  before do
    create(:entity_membership, entity: entity, user: owner, role: 'owner')
  end

  describe 'GET /nexus/api/v1/entities/:slug/members' do
    it 'returns public members' do
      create(:entity_membership, entity: entity, user: member_user, role: 'member')
      sign_in(owner)
      get "/nexus/api/v1/entities/#{entity.slug}/members"
      expect(response).to have_http_status(:ok)
      expect(json_response['members']).to be_an(Array)
      expect(json_response['members'].length).to eq(2)
    end

    it 'hides private members from non-managers' do
      create(:entity_membership, entity: entity, user: member_user, role: 'member', visibility: 'private')
      sign_in(member_user)
      get "/nexus/api/v1/entities/#{entity.slug}/members"
      expect(response).to have_http_status(:ok)
      roles = json_response['members'].map { |m| m['role'] }
      expect(roles).to include('owner')
      expect(roles).not_to include('member')
    end
  end

  describe 'POST /nexus/api/v1/entities/:slug/members' do
    it 'adds a member with a valid role for company' do
      new_member = create(:user)
      sign_in(owner)
      post "/nexus/api/v1/entities/#{entity.slug}/members", params: {
        user_id: new_member.id,
        role: 'employee'
      }
      expect(response).to have_http_status(:created)
      expect(json_response['member']['role']).to eq('employee')
    end

    it 'rejects an invalid role for company' do
      new_member = create(:user)
      sign_in(owner)
      post "/nexus/api/v1/entities/#{entity.slug}/members", params: {
        user_id: new_member.id,
        role: 'speaker'
      }
      expect(response).to have_http_status(:unprocessable_entity)
      expect(json_response['errors'].first).to include('not valid for company')
    end

    it 'accepts event-specific roles for event entities' do
      event = create(:entity, :event, owner: owner)
      create(:entity_membership, entity: event, user: owner, role: 'owner')
      new_member = create(:user)
      sign_in(owner)
      post "/nexus/api/v1/entities/#{event.slug}/members", params: {
        user_id: new_member.id,
        role: 'speaker'
      }
      expect(response).to have_http_status(:created)
      expect(json_response['member']['role']).to eq('speaker')
    end

    it 'denies non-managers from adding members' do
      sign_in(member_user)
      post "/nexus/api/v1/entities/#{entity.slug}/members", params: {
        user_id: create(:user).id
      }
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'PATCH /nexus/api/v1/entities/:slug/members/:id' do
    it 'updates a member role' do
      membership = create(:entity_membership, entity: entity, user: member_user, role: 'member')
      sign_in(owner)
      patch "/nexus/api/v1/entities/#{entity.slug}/members/#{membership.id}", params: { role: 'manager' }
      expect(response).to have_http_status(:ok)
      expect(json_response['member']['role']).to eq('manager')
    end

    it 'rejects invalid role on update' do
      membership = create(:entity_membership, entity: entity, user: member_user, role: 'member')
      sign_in(owner)
      patch "/nexus/api/v1/entities/#{entity.slug}/members/#{membership.id}", params: { role: 'speaker' }
      expect(response).to have_http_status(:unprocessable_entity)
    end

    it 'prevents changing the owner role' do
      owner_membership = entity.memberships.find_by(role: 'owner')
      sign_in(owner)
      patch "/nexus/api/v1/entities/#{entity.slug}/members/#{owner_membership.id}", params: { role: 'admin' }
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'DELETE /nexus/api/v1/entities/:slug/members/:id' do
    it 'soft-removes a member' do
      membership = create(:entity_membership, entity: entity, user: member_user)
      sign_in(owner)
      delete "/nexus/api/v1/entities/#{entity.slug}/members/#{membership.id}"
      expect(response).to have_http_status(:no_content)
      expect(membership.reload.ended_at).not_to be_nil
    end

    it 'prevents removing the owner' do
      owner_membership = entity.memberships.find_by(role: 'owner')
      sign_in(owner)
      delete "/nexus/api/v1/entities/#{entity.slug}/members/#{owner_membership.id}"
      expect(response).to have_http_status(:forbidden)
    end
  end

  describe 'GET /nexus/api/v1/entities/:slug/members/roles' do
    it 'returns allowed roles for company entity' do
      sign_in(owner)
      get "/nexus/api/v1/entities/#{entity.slug}/members/roles"
      expect(response).to have_http_status(:ok)
      roles = json_response['roles']
      expect(roles).to include('owner', 'admin', 'member', 'manager', 'employee', 'intern')
      expect(roles).not_to include('speaker', 'moderator')
    end

    it 'returns allowed roles for event entity' do
      event = create(:entity, :event, owner: owner)
      create(:entity_membership, entity: event, user: owner, role: 'owner')
      sign_in(owner)
      get "/nexus/api/v1/entities/#{event.slug}/members/roles"
      expect(response).to have_http_status(:ok)
      roles = json_response['roles']
      expect(roles).to include('owner', 'admin', 'member', 'moderator', 'speaker', 'volunteer', 'attendee')
      expect(roles).not_to include('manager', 'employee')
    end
  end
end
