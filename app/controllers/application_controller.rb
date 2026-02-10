class ApplicationController < ActionController::API
  include ActionController::Cookies
  include Pundit::Authorization
  include PaginationSerializer
  include UserSerializer
  include CategorySerializer
  include PostSerializer

  before_action :authenticate_user!

  rescue_from ActiveRecord::RecordNotFound, with: :not_found
  rescue_from ActiveRecord::RecordInvalid, with: :unprocessable_entity
  rescue_from ActionController::ParameterMissing, with: :bad_request
  rescue_from Pundit::NotAuthorizedError, with: :forbidden

  # Tüm controller’larda RecordNotFound hatalarını yakala
  rescue_from ActiveRecord::RecordNotFound do |exception|
    Rails.logger.warn "Record not found: #{exception.class} - #{exception.message}, user_id=#{current_user&.id}"

    render json: { error: "Record not found" }, status: :not_found
  end

  # Optional: diğer global hatalar
  rescue_from ActiveRecord::RecordInvalid do |exception|
    Rails.logger.warn "Validation failed: #{exception.record.errors.full_messages.join(', ')}"
    render json: { error: exception.record.errors.full_messages }, status: :unprocessable_entity
  end

  private

  def current_user
    return @current_user if defined?(@current_user)

    @current_user = User.find_by(id: session[:user_id]) if session[:user_id]
  end

  def authenticate_user!
    unless current_user
      render json: { error: "Unauthorized" }, status: :unauthorized
      return
    end

    unless current_user.account_status == 'active'
      session.delete(:user_id)
      render json: { error: "Account is #{current_user.account_status}" }, status: :forbidden
    end
  end

  def not_found(exception)
    render json: { error: exception.message }, status: :not_found
  end

  def unprocessable_entity(exception)
    render json: { error: exception.record.errors.full_messages }, status: :unprocessable_entity
  end

  def bad_request(exception)
    render json: { error: exception.message }, status: :bad_request
  end

  def forbidden(_exception = nil)
    render json: { error: "You are not authorized to perform this action" }, status: :forbidden
  end
end
