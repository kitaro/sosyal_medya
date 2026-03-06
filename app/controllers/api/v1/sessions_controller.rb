module Api
  module V1
    class SessionsController < ApplicationController
      include GeoLocatable
      skip_before_action :authenticate_user!, only: [:create, :me]
      skip_before_action :require_active_account!, only: [:create, :me, :destroy]

      # POST /api/v1/login
      def create
        @user = User.find_by(email: params[:email])

        if @user&.authenticate(params[:password])
          if @user.account_status == 'deleted'
            render json: { error: I18n.t('session.account_inactive'), reason: 'account_deleted' }, status: :forbidden
            return
          end

          # Auto-unsuspend if suspension has expired
          if @user.account_status == 'suspended' && @user.suspended_until.present? && @user.suspended_until <= Time.current
            @user.update!(account_status: 'active', suspended_until: nil)
          end

          if @user.email_verified?
            reset_session
            session[:user_id] = @user.id

            # Signed cookie for ActionCable WebSocket auth
            cookies.signed[:user_id] = {
              value: @user.id,
              httponly: true,
              same_site: :lax,
              secure: Rails.env.production?
            }

            # Log the login
            UserLoginLog.create!(
              user: @user,
              ip_address: request.remote_ip,
              user_agent: request.user_agent,
              device_type: detect_device_type(request.user_agent),
              browser: detect_browser(request.user_agent),
              os: detect_os(request.user_agent),
              country: get_country_from_ip(request.remote_ip),
              city: get_city_from_ip(request.remote_ip),
              login_successful: true
            )

            # Update stats
            @user.stat.record_sign_in(request.remote_ip)

            render json: {
              message: @user.account_status == 'suspended' ? I18n.t('session.account_suspended') : I18n.t('session.logged_in'),
              user: {
                id: @user.id,
                username: @user.username,
                email: @user.email,
                is_admin: @user.is_admin,
                account_status: @user.account_status,
                suspended_until: @user.suspended_until,
                profile: {
                  full_name: @user.profile&.full_name,
                  bio: @user.profile&.bio,
                  avatar_url: @user.profile&.avatar_url,
                  city: @user.profile&.city,
                  country: @user.profile&.country,
                  website: @user.profile&.website,
                  cover_photo_url: @user.profile&.cover_photo_url,
                  birth_date: @user.profile&.birth_date
                }
              }
            }
          else
            render json: { error: I18n.t('session.verify_email'), reason: 'email_not_verified' }, status: :forbidden
          end
        else
          # Log failed attempt
          if @user
            UserLoginLog.create!(
              user: @user,
              ip_address: request.remote_ip,
              user_agent: request.user_agent,
              login_successful: false,
              failure_reason: 'wrong_password'
            )
          end

          render json: { error: I18n.t('session.invalid_credentials') }, status: :unauthorized
        end
      end

      # DELETE /api/v1/logout
      def destroy
        reset_session
        cookies.delete(:user_id)
        render json: { message: I18n.t('session.logged_out') }
      end

      # GET /api/v1/me
      def me
        unless current_user
          render json: { user: nil }
          return
        end

        profile = current_user.profile
        stat = current_user.stat
        pref = current_user.preference

        render json: {
          user: {
            id: current_user.id,
            username: current_user.username,
            email: current_user.email,
            is_admin: current_user.is_admin,
            account_status: current_user.account_status,
            suspended_until: current_user.suspended_until,
            profile: {
              full_name: profile&.full_name,
              bio: profile&.bio,
              motto: profile&.motto,
              avatar_url: profile&.avatar_url,
              cover_photo_url: profile&.cover_photo_url,
              city: profile&.city,
              country: profile&.country,
              website: profile&.website,
              birth_date: profile&.birth_date,
              gender: profile&.gender
            },
            stats: {
              posts_count: stat&.posts_count || 0,
              followers_count: stat&.followers_count || 0,
              following_count: stat&.following_count || 0,
              likes_received_count: stat&.likes_received_count || 0,
              last_sign_in_at: stat&.last_sign_in_at,
              last_activity_at: stat&.last_activity_at
            },
            preferences: {
              theme: pref&.theme,
              locale: pref&.locale,
              timezone: pref&.timezone,
              profile_visibility: pref&.profile_visibility,
              show_online_status: pref&.show_online_status,
              allow_dms_from: pref&.allow_dms_from,
              show_read_receipts: pref&.show_read_receipts,
              show_typing_indicator: pref&.show_typing_indicator,
              notification_settings: pref&.notification_settings
            },
            username_change_info: current_user.username_change_info
          }
        }
      end

      private

      def detect_device_type(user_agent)
        return 'mobile' if user_agent =~ /Mobile|Android|iPhone/i
        return 'tablet' if user_agent =~ /iPad|Tablet/i
        'desktop'
      end

      def detect_browser(user_agent)
        return 'Chrome' if user_agent =~ /Chrome/i
        return 'Firefox' if user_agent =~ /Firefox/i
        return 'Safari' if user_agent =~ /Safari/i
        'Unknown'
      end

      def detect_os(user_agent)
        return 'iOS' if user_agent =~ /iPhone|iPad/i
        return 'Android' if user_agent =~ /Android/i
        return 'Windows' if user_agent =~ /Windows/i
        return 'macOS' if user_agent =~ /Mac OS X/i
        'Unknown'
      end

    end
  end
end
