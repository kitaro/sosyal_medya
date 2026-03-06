module NexusEntities
  module EntitySerializer
    private

    def serialize_entity(entity, detailed: false)
      data = {
        id: entity.id,
        entity_type: entity.entity_type,
        name: entity.name,
        slug: entity.slug,
        description: entity.description,
        avatar_url: entity.avatar_url,
        cover_url: entity.cover_url,
        visibility: entity.visibility,
        verified: entity.verified,
        location: entity.location,
        website: entity.website,
        members_count: entity.members_count,
        followers_count: entity.followers_count,
        starts_at: entity.starts_at,
        ends_at: entity.ends_at,
        created_at: entity.created_at,
        owner: {
          id: entity.owner.id,
          username: entity.owner.username,
          avatar_url: entity.owner.profile&.avatar_url
        }
      }

      if detailed
        data[:metadata] = entity.metadata
        data[:is_owner] = current_user&.id == entity.owner_id
        data[:is_member] = current_user ? entity.memberships.exists?(user_id: current_user.id) : false
      end

      data
    end

    def serialize_entity_compact(entity)
      {
        id: entity.id,
        entity_type: entity.entity_type,
        name: entity.name,
        slug: entity.slug,
        avatar_url: entity.avatar_url,
        verified: entity.verified
      }
    end

    def serialize_membership(membership)
      {
        id: membership.id,
        role: membership.role,
        started_at: membership.started_at,
        ended_at: membership.ended_at,
        visibility: membership.visibility,
        user: {
          id: membership.user.id,
          username: membership.user.username,
          full_name: membership.user.profile&.full_name,
          avatar_url: membership.user.profile&.avatar_url
        }
      }
    end

    def serialize_connection(connection)
      {
        id: connection.id,
        connection_type: connection.connection_type,
        target: serialize_entity_compact(connection.target_entity),
        created_at: connection.created_at
      }
    end
  end
end
