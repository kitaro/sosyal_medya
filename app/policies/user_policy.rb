class UserPolicy < ApplicationPolicy
  def show?
    true
  end

  def update?
    user&.id == record.id
  end

  def destroy?
    admin?
  end

  def followers?
    true
  end

  def following?
    true
  end

  def posts?
    true
  end
end
