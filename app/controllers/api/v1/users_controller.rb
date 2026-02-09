module Api
  module V1
    class UsersController < ApplicationController
      include GeoLocatable
      skip_before_action :authenticate_user!, only: [ :create, :show, :posts ]
      before_action :set_user, only: [ :show, :update, :posts ]

      # GET /api/v1/users/:id
      def show
        render json: {
          user: serialize_user_full(@user),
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
            user: serialize_user_full(@user)
          }, status: :created
        else
          render json: { errors: @user.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # PATCH /api/v1/users/:id
      def update
        authorize @user

        if @user.profile.update(profile_params)
          render json: { user: serialize_user_full(@user), profile: @user.profile }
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
          followers: @followers.map { |u| serialize_user_full(u) },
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
          following: @following.map { |u| serialize_user_full(u) },
          total: @user.stat.following_count,
          meta: pagination_meta(@following)
        }
      end

      # GET /api/v1/users/:id/posts
      def posts
        scope = @user.posts

        if current_user&.id == @user.id
          # Kendi profilim: tüm postlarımı göreyim
        elsif current_user && Followship.where(follower_id: current_user.id, followed_id: @user.id, status: 'accepted').exists?
          # Takip ettiğim kullanıcı: public + followers
          scope = scope.where(visibility: %w[public followers])
        else
          # Takipçisi değilim veya giriş yapmamış: sadece public
          scope = scope.where(visibility: 'public')
        end

        @posts = scope.includes(:primary_category, :post_images, user: :user_profile)
                      .order(created_at: :desc)
                      .page(params[:page])
                      .per(20)

        liked_ids, bookmarked_ids, reposted_ids = preload_current_user_state(@posts, current_user)

        render json: {
          posts: @posts.map { |p| serialize_post(p, include_visibility: true, include_reposts_count: true, include_category: true, include_media: true, liked_post_ids: liked_ids, bookmarked_post_ids: bookmarked_ids, reposted_post_ids: reposted_ids) },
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
    end
  end
end
