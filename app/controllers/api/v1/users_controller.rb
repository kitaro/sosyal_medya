module Api
  module V1
    class UsersController < ApplicationController
      skip_before_action :authenticate_user!, only: [ :create, :show ]
      before_action :set_user, only: [ :show, :update, :posts ]

      # GET /api/v1/users/:id
      def show
        render json: {
          user: user_json(@user),
          profile: @user.profile,
          stats: @user.stat,
          is_following: current_user&.following?(@user),
          follow_requested: current_user&.follow_requested?(@user)
        }
      end

      # POST /api/v1/users (Registration)
      def create
        @user = User.new(user_params)

        if @user.save
          # Create email verification token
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

          render json: {
            message: 'User created successfully. Please check your email for verification.',
            user: user_json(@user)
          }, status: :created
        else
          render json: { errors: @user.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # PATCH /api/v1/users/:id
      def update
        authorize_user!(@user)

        if @user.profile.update(profile_params)
          render json: { user: user_json(@user), profile: @user.profile }
        else
          render json: { errors: @user.profile.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # GET /api/v1/users/:id/followers
      def followers
        @user = User.find(params[:id])
        @followers = @user.followers
                          .joins(:followships_as_follower)
                          .where(followships: { status: 'accepted' })
                          .includes(:user_profile)
                          .page(params[:page])
                          .per(20)

        render json: {
          followers: @followers.map { |u| user_json(u) },
          total: @user.stat.followers_count
        }
      end

      # GET /api/v1/users/:id/following
      def following
        @user = User.find(params[:id])
        @following = @user.following
                          .joins(:followships_as_followed)
                          .where(followships: { status: 'accepted' })
                          .includes(:user_profile)
                          .page(params[:page])
                          .per(20)

        render json: {
          following: @following.map { |u| user_json(u) },
          total: @user.stat.following_count
        }
      end

      # GET /api/v1/users/:id/posts
      def posts
        if @user
          user_posts = @user.posts.order(created_at: :desc)
          render json: { posts: user_posts }
        else
          render json: { error: "Kullanıcı bulunamadı" }, status: :not_found
        end
      end

      private

      def set_user
        @user = User.includes(:user_profile, :user_stat).find(params[:id])
      end

      def user_params
        params.require(:user).permit(:email, :username, :password, :password_confirmation)
      end

      def profile_params
        params.require(:profile).permit(:full_name, :bio, :avatar_url, :cover_photo_url, :website, :birth_date, :gender, :country, :city)
      end

      def authorize_user!(user)
        unless current_user == user
          render json: { error: 'Unauthorized' }, status: :unauthorized
        end
      end

      def user_json(user)
        {
          id: user.id,
          username: user.username,
          email: user.email,
          full_name: user.profile.full_name,
          bio: user.profile.bio,
          avatar_url: user.profile.avatar_url,
          created_at: user.created_at
        }
      end

      def get_country_from_ip(ip)
        # Implement with GeoIP gem or API
        'TR'
      end
    end
  end
end
