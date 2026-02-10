class CommentPolicy < ApplicationPolicy
  def create?
    user.present?
  end

  def update?
    owner?
  end

  def destroy?
    owner? || post_owner? || admin?
  end

  private

  def post_owner?
    record.post.user_id == user&.id
  end
end
