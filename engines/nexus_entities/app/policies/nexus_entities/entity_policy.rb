module NexusEntities
  class EntityPolicy < ::ApplicationPolicy
    def show?
      return true if record.visibility == "public"
      return true if user&.id == record.owner_id
      return true if record.managed_by?(user)
      record.visibility == "followers" && record.memberships.exists?(user_id: user&.id)
    end

    def update?
      record.managed_by?(user)
    end

    def destroy?
      user&.id == record.owner_id || user&.is_admin
    end

    def manage_members?
      record.managed_by?(user)
    end

    def manage_connections?
      record.managed_by?(user)
    end
  end
end
