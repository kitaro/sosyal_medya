module Api
  module V1
    class SessionsController < ApplicationController
      skip_before_action :authenticate_user!, only: [:create]

      # POST /api/v1/login
      def create
        @user = User.find_by(email: params[:email])

        if @user&.authenticate(params[:password])
          if @user.email_verified?
            session[:user_id] = @user.id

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
              message: 'Logged in successfully',
              user: {
                id: @user.id,
                username: @user.username,
                email: @user.email,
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
            render json: { error: 'Please verify your email first' }, status: :forbidden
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

          render json: { error: 'Invalid email or password' }, status: :unauthorized
        end
      end

      # DELETE /api/v1/logout
      def destroy
        session[:user_id] = nil
        render json: { message: 'Logged out successfully' }
      end

      # GET /api/v1/me
      def me
        render json: {
          user: {
            id: current_user.id,
            username: current_user.username,
            email: current_user.email,
            profile: current_user.profile,
            stats: current_user.stat,
            preferences: current_user.preference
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

      def get_country_from_ip(ip)
        'TR' # Implement with GeoIP
      end

      def get_city_from_ip(ip)
        'Istanbul' # Implement with GeoIP
      end
    end
  end
end
