class CategoryPolicy < ApplicationPolicy
  def create?
    user.present?
  end

  def update?
    return false if record.system_category?

    owner? || admin?
  end

  def destroy?
    return false if record.system_category?

    owner? || admin?
  end
end
