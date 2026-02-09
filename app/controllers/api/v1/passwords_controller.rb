module Api
  module V1
    class PasswordsController < ApplicationController
      include GeoLocatable
      skip_before_action :authenticate_user!

      # POST /api/v1/forgot_password
      def forgot
        @user = User.find_by(email: params[:email])

        unless @user
          # Don't reveal if user exists or not
          render json: { message: 'If the email exists, you will receive password reset instructions.' }
          return
        end

        # Invalidate old password reset tokens
        @user.user_tokens.where(token_type: 'password_reset', used_at: nil).update_all(used_at: Time.current)

        # Create new token - plain text kullanıcıya gönderilecek, hash DB'de saklanacak
        raw_token = UserToken.generate_token
        token = UserToken.create!(
          user: @user,
          token: UserToken.hash_token(raw_token),
          token_type: 'password_reset',
          expires_at: 1.hour.from_now,
          created_ip_address: request.remote_ip,
          created_country: get_country_from_ip(request.remote_ip)
        )

        # Send password reset email with raw_token
        # UserMailer.password_reset(@user, raw_token).deliver_later

        render json: { message: 'If the email exists, you will receive password reset instructions.' }
      end

      # POST /api/v1/reset_password
      def reset
        token_string = params[:token]
        new_password = params[:password]
        password_confirmation = params[:password_confirmation]

        # Find token
        hashed_token = UserToken.hash_token(token_string)
        @token = UserToken.find_by(token: hashed_token, token_type: 'password_reset')

        unless @token
          render json: { error: 'Invalid or expired token' }, status: :not_found
          return
        end

        # Check if token is valid
        unless @token.valid_token?
          render json: { error: 'Token has expired or already been used' }, status: :unprocessable_entity
          return
        end

        # Validate passwords match
        unless new_password == password_confirmation
          render json: { error: 'Passwords do not match' }, status: :unprocessable_entity
          return
        end

        # Mark token as used
        @token.mark_as_used!(
          request.remote_ip,
          get_country_from_ip(request.remote_ip)
        )

        # Check for suspicious usage
        if @token.different_country?
          Rails.logger.warn "Suspicious password reset: Token created in #{@token.created_country}, used in #{@token.used_country}"

          # Send alert email
          # UserMailer.suspicious_password_reset(@token.user, @token).deliver_later
        end

        # Update password
        if @token.user.update(password: new_password, password_confirmation: password_confirmation)
          render json: { message: 'Password reset successfully' }
        else
          render json: { errors: @token.user.errors.full_messages }, status: :unprocessable_entity
        end
      end

      private
    end
  end
end
