module Api
  module V1
    class VerificationsController < ApplicationController
      include GeoLocatable
      skip_before_action :authenticate_user!

      # POST /api/v1/verify_email
      def verify_email
        token_string = params[:token]

        # Find token
        hashed_token = UserToken.hash_token(token_string)
        @token = UserToken.find_by(token: hashed_token, token_type: 'email_verification')

        unless @token
          render json: { error: I18n.t('verification.invalid_token') }, status: :not_found
          return
        end

        # Check if token is valid
        unless @token.valid_token?
          render json: { error: I18n.t('verification.token_expired') }, status: :unprocessable_entity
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
            warning: I18n.t('verification.suspicious'),
            verified: true
          }
          return
        end

        # Verify email
        @token.user.update!(email_verified: true)

        render json: {
          message: I18n.t('verification.success'),
          user: {
            id: @token.user.id,
            username: @token.user.username,
            email_verified: true
          }
        }
      end

      # POST /api/v1/resend_verification
      #
      # Güvenlik: Kullanıcı var/yok, doğrulanmış/doğrulanmamış fark etmeksizin
      # aynı başarı mesajı döner. Bu sayede saldırgan e-posta adreslerini
      # enumerate edemez.
      def resend_verification
        @user = User.find_by(email: params[:email]&.strip&.downcase)

        # Kullanıcı yoksa veya zaten doğrulanmışsa → sessizce aynı mesajı dön
        unless @user && !@user.email_verified?
          render json: { message: I18n.t('verification.resent') }
          return
        end

        # Spam koruması: son 5 dakika içinde gönderilmişse tekrar gönderme
        # updated_at kullanılır çünkü token yeniden gönderildiğinde touch yapılır
        recently_sent = @user.user_tokens
          .where(token_type: 'email_verification', used_at: nil)
          .where('updated_at > ?', 5.minutes.ago)
          .exists?

        if recently_sent
          render json: { error: I18n.t('verification.cooldown') }, status: :too_many_requests
          return
        end

        # Geçerli (süresi dolmamış, kullanılmamış) token varsa onu tekrar gönder
        existing_token = @user.user_tokens
          .where(token_type: 'email_verification')
          .active
          .order(created_at: :desc)
          .first

        token = existing_token || UserToken.create_email_verification!(@user,
          ip_address: request.remote_ip,
          country: get_country_from_ip(request.remote_ip)
        )

        # Cooldown takibi: updated_at'i şimdiye güncelle
        token.touch

        # Send verification email
        # UserMailer.verification_email(@user, token.token).deliver_later

        render json: { message: I18n.t('verification.resent') }
      end

    end
  end
end
