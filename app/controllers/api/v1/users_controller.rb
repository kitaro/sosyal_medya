module Api
  module V1
    class UsersController < ApplicationController
      include GeoLocatable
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
            token_type: "email_verification",
            expires_at: 24.hours.from_now,
            created_ip_address: request.remote_ip,
            created_country: get_country_from_ip(request.remote_ip)
          )

          # Send verification email
          # UserMailer.verification_email(@user, token.token).deliver_later

          render json: {
            message: "User created successfully. Please check your email for verification.",
            user: user_json(@user)
          }, status: :created
        else
          render json: { errors: @user.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # PATCH /api/v1/users/:id
      def update
        authorize @user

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
                          .where(followships: { status: "accepted" })
                          .includes(:user_profile)
                          .page(params[:page])
                          .per(20)

        render json: {
          followers: @followers.map { |u| user_json(u) },
          total: @user.stat.followers_count,
          meta: pagination_meta(@followers)
        }
      end

      # GET /api/v1/users/:id/following
      def following
        @user = User.find(params[:id])
        @following = @user.following
                          .where(followships: { status: "accepted" })
                          .includes(:user_profile)
                          .page(params[:page])
                          .per(20)

        render json: {
          following: @following.map { |u| user_json(u) },
          total: @user.stat.following_count,
          meta: pagination_meta(@following)
        }
      end

      # GET /api/v1/users/:id/posts
      def posts
        @posts = @user.posts
                      .includes(:primary_category, user: :user_profile)
                      .order(created_at: :desc)
                      .page(params[:page])
                      .per(20)

        render json: {
          posts: @posts.map { |p| post_json(p) },
          meta: pagination_meta(@posts)
        }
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

      def post_json(post)
        {
          id: post.id,
          content: post.content,
          likes_count: post.likes_count,
          comments_count: post.comments_count,
          reposts_count: post.reposts_count,
          created_at: post.created_at,
          user: {
            id: post.user.id,
            username: post.user.username,
            avatar_url: post.user.profile.avatar_url
          },
          primary_category: post.primary_category ? {
            id: post.primary_category.id,
            name: post.primary_category.name,
            color: post.primary_category.color
          } : nil
        }
      end

    end
  end
end
