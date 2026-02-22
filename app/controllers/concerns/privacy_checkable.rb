module PrivacyCheckable
  extend ActiveSupport::Concern

  private

  # Private hesap kontrolü — erişim yoksa 403 döner ve true döner.
  # Controller action'da: return if private_profile_restricted?(@user)
  def private_profile_restricted?(user)
    return false unless user.private_account?
    return false if current_user&.id == user.id
    return false if current_user&.following?(user)

    render json: { error: 'This account is private', restricted: true }, status: :forbidden
    true
  end

  # Private kategori kontrolü — sahibi değilse ve public değilse 403.
  # Controller action'da: return if private_category_restricted?(@category)
  def private_category_restricted?(category)
    return false unless category.user_category?
    return false if category.is_public
    return false if current_user&.id == category.user_id

    render json: { error: 'Category not accessible' }, status: :forbidden
    true
  end
end
