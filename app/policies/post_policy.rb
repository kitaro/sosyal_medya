class PostPolicy < ApplicationPolicy
  def show?
    record.visible_to?(user)
  end

  def create?
    user.present?
  end

  def update?
    owner?
  end

  def destroy?
    owner? || admin?
  end
end
