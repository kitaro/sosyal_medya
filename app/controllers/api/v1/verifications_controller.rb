module Api
  module V1
    class VerificationsController < ApplicationController
      skip_before_action :authenticate_user!

      # POST /api/v1/verify_email
      def verify_email
        token_string = params[:token]

        # Find token
        hashed_token = UserToken.hash_token(token_string)
        @token = UserToken.find_by(token: hashed_token, token_type: 'email_verification')

        unless @token
          render json: { error: 'Invalid or expired token' }, status: :not_found
          return
        end

        # Check if token is valid
        unless @token.valid_token?
          render json: { error: 'Token has expired or already been used' }, status: :unprocessable_entity
          return
        end

        # Check for suspicious usage
        @token.mark_as_used!(
          request.remote_ip,
          get_country_from_ip(request.remote_ip)
        )

        if @token.different_country?
          # Log suspicious activity
          Rails.logger.warn "Suspicious email verification: Token created in #{@token.created_country}, used in #{@token.used_country}"

          # Send alert email to user
          # UserMailer.suspicious_verification(@token.user, @token).deliver_later

          render json: {
            warning: 'Email verified, but we detected unusual activity. Please check your email.',
            verified: true
          }
          return
        end

        # Verify email
        @token.user.update!(email_verified: true)

        render json: {
          message: 'Email verified successfully',
          user: {
            id: @token.user.id,
            username: @token.user.username,
            email_verified: true
          }
        }
      end

      # POST /api/v1/resend_verification
      def resend_verification
        @user = User.find_by(email: params[:email])

        unless @user
          render json: { error: 'User not found' }, status: :not_found
          return
        end

        if @user.email_verified?
          render json: { error: 'Email already verified' }, status: :unprocessable_entity
          return
        end

        # Invalidate old tokens
        @user.user_tokens.where(token_type: 'email_verification', used_at: nil).update_all(used_at: Time.current)

        # Create new token
        token = UserToken.create!(
          user: @user,
          token: UserToken.generate_token,
          token_type: 'email_verification',
          expires_at: 24.hours.from_now,
          created_ip_address: request.remote_ip,
          created_country: get_country_from_ip(request.remote_ip)
        )

        # Send verification email
        # UserMailer.verification_email(@user, token.token).deliver_later

        render json: { message: 'Verification email sent. Please check your inbox.' }
      end

      private

      def get_country_from_ip(ip)
        # Implement with GeoIP gem or API
        'TR'
      end
    end
  end
end
