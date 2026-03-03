class ApplicationController < ActionController::API
  include ActionController::Cookies
  include Pundit::Authorization
  include PaginationSerializer
  include UserSerializer
  include CategorySerializer
  include PostSerializer
  include ConversationSerializer
  include MessageSerializer
  include HashtagSerializer

  before_action :set_locale
  before_action :authenticate_user!
  before_action :require_active_account!
  after_action :touch_last_seen

  rescue_from ActionController::ParameterMissing, with: :bad_request
  rescue_from Pundit::NotAuthorizedError, with: :forbidden

  rescue_from ActiveRecord::RecordNotFound do |exception|
    Rails.logger.warn "Record not found: #{exception.class} - #{exception.message}, user_id=#{current_user&.id}"
    render json: { error: "Record not found" }, status: :not_found
  end

  rescue_from ActiveRecord::RecordInvalid do |exception|
    Rails.logger.warn "Validation failed: #{exception.record.errors.full_messages.join(', ')}"
    render json: { error: exception.record.errors.full_messages }, status: :unprocessable_entity
  end

  private

  def set_locale
    locale = request.headers['Accept-Language']&.scan(/\A[a-z]{2}/)&.first
    I18n.locale = I18n.available_locales.map(&:to_s).include?(locale) ? locale : I18n.default_locale
  end

  def current_user
    return @current_user if defined?(@current_user)

    @current_user = User.find_by(id: session[:user_id]) if session[:user_id]
  end

  def authenticate_user!
    unless current_user
      render json: { error: "Unauthorized" }, status: :unauthorized
      return
    end

    if current_user.account_status == 'deleted'
      reset_session
      render json: { error: I18n.t('session.account_inactive'), reason: 'account_deleted' }, status: :forbidden
      return
    end
  end

  # Suspended kullanıcılar sadece /me ve /logout kullanabilir
  # Süresi dolan askıya almalar otomatik kaldırılır
  def require_active_account!
    return unless current_user&.account_status == 'suspended'

    if current_user.suspended_until.present? && current_user.suspended_until <= Time.current
      current_user.update!(account_status: 'active', suspended_until: nil)
      return
    end

    render json: { error: I18n.t('session.account_suspended'), reason: 'account_suspended' }, status: :forbidden
  end

  def touch_last_seen
    return unless current_user
    return if current_user.last_seen_at && current_user.last_seen_at > 5.minutes.ago

    current_user.update_column(:last_seen_at, Time.current)
  end

  def bad_request(exception)
    render json: { error: exception.message }, status: :bad_request
  end

  def forbidden(_exception = nil)
    render json: { error: "You are not authorized to perform this action" }, status: :forbidden
  end

  # Gönderen hesap DM gönderebilecek durumda mı?
  # E-posta doğrulanmamış veya 3 günden yeni hesaplar DM atamaz.
  DM_ACCOUNT_AGE_DAYS = 3

  # SECURITY: Only accept URLs from our own blob storage
  def valid_upload_url?(url)
    return false if url.blank?

    blob_host = request.base_url
    url.start_with?("#{blob_host}/rails/active_storage/")
  end

  def can_send_dm?(user = current_user)
    return false unless user.email_verified?
    return false if user.created_at > DM_ACCOUNT_AGE_DAYS.days.ago

    true
  end

  # sender, target_user'a DM atabilir mi?
  def can_dm?(target_user, sender = current_user)
    return false if sender&.any_block_between?(target_user)

    setting = target_user.preference.allow_dms_from

    case setting
    when 'everyone'
      true
    when 'following'
      target_user.following?(sender)
    when 'nobody'
      false
    else
      true
    end
  end
end
