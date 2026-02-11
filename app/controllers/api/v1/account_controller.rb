module Api
  module V1
    class AccountController < ApplicationController
      include GeoLocatable
      skip_before_action :authenticate_user!, only: [:confirm_email_change]

      # POST /api/v1/account/change_email
      #
      # Yeni e-posta adresi için doğrulama maili gönderir.
      # Mevcut şifre doğrulaması gerekir.
      def change_email
        new_email = params[:new_email]&.strip&.downcase
        password = params[:password]

        # Şifre doğrulama
        unless current_user.authenticate(password)
          render json: { error: I18n.t('account.invalid_password') }, status: :unauthorized
          return
        end

        # E-posta formatı kontrolü
        unless new_email&.match?(URI::MailTo::EMAIL_REGEXP)
          render json: { error: I18n.t('account.invalid_email') }, status: :unprocessable_entity
          return
        end

        # Aynı e-posta kontrolü
        if new_email == current_user.email.downcase
          render json: { error: I18n.t('account.same_email') }, status: :unprocessable_entity
          return
        end

        # E-posta zaten kullanılıyor mu
        if User.where("LOWER(email) = LOWER(?)", new_email).exists?
          render json: { error: I18n.t('account.email_taken') }, status: :unprocessable_entity
          return
        end

        # Cooldown: 24 saatte 1 değişiklik talebi
        recent_request = current_user.user_tokens
          .where(token_type: 'email_change', used_at: nil)
          .where('created_at > ?', 24.hours.ago)
          .exists?

        if recent_request
          render json: { error: I18n.t('account.email_change_cooldown') }, status: :too_many_requests
          return
        end

        # Eski bekleyen token'ları iptal et
        current_user.user_tokens
          .where(token_type: 'email_change', used_at: nil)
          .update_all(used_at: Time.current)

        # Yeni token oluştur
        _token_record, raw_token = UserToken.create_email_change!(
          current_user,
          new_email: new_email,
          ip_address: request.remote_ip,
          country: get_country_from_ip(request.remote_ip)
        )

        # Yeni e-postaya doğrulama maili gönder
        # UserMailer.email_change_verification(current_user, new_email, raw_token).deliver_later

        # Eski e-postaya bildirim gönder
        # UserMailer.email_change_notification(current_user).deliver_later

        render json: {
          message: I18n.t('account.email_change_sent'),
          pending_email: new_email
        }
      end

      # POST /api/v1/account/change_password
      #
      # Authenticated kullanıcı için şifre değiştirme.
      # Mevcut şifre doğrulaması gerekir.
      def change_password
        current_password = params[:current_password]
        new_password = params[:new_password]
        new_password_confirmation = params[:new_password_confirmation]

        # Mevcut şifre doğrulama
        unless current_user.authenticate(current_password)
          render json: { error: I18n.t('account.invalid_password') }, status: :unauthorized
          return
        end

        # Yeni şifre boş mu
        if new_password.blank?
          render json: { error: I18n.t('account.password_required') }, status: :unprocessable_entity
          return
        end

        # Yeni şifre ile eski şifre aynı mı
        if current_user.authenticate(new_password)
          render json: { error: I18n.t('account.same_password') }, status: :unprocessable_entity
          return
        end

        # Şifrelerin eşleşme kontrolü
        unless new_password == new_password_confirmation
          render json: { error: I18n.t('account.passwords_not_match') }, status: :unprocessable_entity
          return
        end

        # Şifreyi güncelle (model validation'lar format/uzunluk kontrol eder)
        if current_user.update(password: new_password, password_confirmation: new_password_confirmation)
          render json: { message: I18n.t('account.password_changed') }
        else
          render json: { error: current_user.errors.full_messages.join(', ') }, status: :unprocessable_entity
        end
      end

      # POST /api/v1/account/confirm_email_change
      #
      # Yeni e-posta doğrulama token'ı ile e-postayı günceller.
      # Bu endpoint authentication gerektirmez (link mail'den gelir).
      def confirm_email_change
        token_string = params[:token]

        hashed_token = UserToken.hash_token(token_string)
        @token = UserToken.find_by(token: hashed_token, token_type: 'email_change')

        unless @token
          render json: { error: I18n.t('verification.invalid_token') }, status: :not_found
          return
        end

        unless @token.valid_token?
          render json: { error: I18n.t('verification.token_expired') }, status: :unprocessable_entity
          return
        end

        new_email = @token.metadata&.dig('pending_email')
        unless new_email.present?
          render json: { error: I18n.t('verification.invalid_token') }, status: :unprocessable_entity
          return
        end

        # Son kontrol: e-posta hala müsait mi
        if User.where("LOWER(email) = LOWER(?)", new_email).where.not(id: @token.user_id).exists?
          render json: { error: I18n.t('account.email_taken') }, status: :unprocessable_entity
          return
        end

        # Token'ı kullanıldı olarak işaretle
        @token.mark_as_used!(
          request.remote_ip,
          get_country_from_ip(request.remote_ip)
        )

        # E-postayı güncelle
        old_email = @token.user.email
        @token.user.update!(email: new_email)

        Rails.logger.info "Email changed for user #{@token.user.id}: #{old_email} → #{new_email}"

        render json: {
          message: I18n.t('account.email_changed'),
          user: {
            id: @token.user.id,
            username: @token.user.username,
            email: new_email
          }
        }
      end
    end
  end
end
