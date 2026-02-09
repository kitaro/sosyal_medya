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
        per_page = (params[:per_page] || 20).to_i
        page = (params[:page] || 1).to_i
        user_id = @user.id.to_i

        # Visibility koşulu
        visibility_condition = if current_user&.id == @user.id
                                 "1=1"
                               elsif current_user && Followship.where(follower_id: current_user.id, followed_id: @user.id, status: 'accepted').exists?
                                 "posts.visibility IN ('public', 'followers')"
                               else
                                 "posts.visibility = 'public'"
                               end

        # Kullanıcının kendi postları
        regular_sql = <<~SQL
          SELECT posts.id AS post_id, posts.created_at AS feed_time,
                 NULL::integer AS repost_user_id, NULL::varchar AS repost_username,
                 NULL::text AS repost_comment
          FROM posts
          WHERE posts.user_id = #{user_id} AND #{visibility_condition}
        SQL

        # Kullanıcının repost'ları
        repost_sql = <<~SQL
          SELECT reposts.original_post_id AS post_id, reposts.created_at AS feed_time,
                 reposts.user_id AS repost_user_id, users.username AS repost_username,
                 reposts.comment AS repost_comment
          FROM reposts
          INNER JOIN users ON users.id = reposts.user_id
          INNER JOIN posts ON posts.id = reposts.original_post_id
          WHERE reposts.user_id = #{user_id}
        SQL

        # type parametresine göre filtrele
        source_sql = case params[:type]
                     when 'reposts'
                       repost_sql
                     when 'posts'
                       regular_sql
                     else
                       "(#{regular_sql}) UNION ALL (#{repost_sql})"
                     end

        count_sql = "SELECT COUNT(*) FROM (#{source_sql}) AS profile_feed"
        total_count = ActiveRecord::Base.connection.select_value(count_sql).to_i
        total_pages = [ 1, (total_count.to_f / per_page).ceil ].max

        offset = (page - 1) * per_page
        feed_sql = "#{source_sql} ORDER BY feed_time DESC LIMIT #{per_page} OFFSET #{offset}"
        feed_rows = ActiveRecord::Base.connection.select_all(feed_sql).to_a

        # Post'ları yükle
        post_ids = feed_rows.map { |r| r['post_id'] }.uniq
        posts_map = Post.includes(:primary_category, :post_images, :post_media, user: :user_profile)
                        .where(id: post_ids)
                        .index_by(&:id)

        # Current user state
        liked_ids, bookmarked_ids, reposted_ids = preload_current_user_state_from_ids(post_ids, current_user)

        render json: {
          posts: feed_rows.filter_map do |row|
            post = posts_map[row['post_id']]
            next unless post

            data = {
              id: post.id,
              content: post.content,
              likes_count: post.likes_count,
              comments_count: post.comments_count,
              reposts_count: post.reposts_count,
              created_at: post.created_at,
              user: {
                id: post.user.id,
                username: post.user.username,
                avatar_url: post.user.user_profile&.avatar_url
              },
              visibility: post.visibility,
              liked_by_current_user: liked_ids.include?(post.id),
              bookmarked_by_current_user: bookmarked_ids.include?(post.id),
              reposted_by_current_user: reposted_ids.key?(post.id),
              current_user_repost_id: reposted_ids[post.id],
              images: post.post_images.map { |img| { url: img.image_url } },
              primary_category: post.primary_category ? { id: post.primary_category.id, name: post.primary_category.name, color: post.primary_category.color } : nil,
              feed_item_key: row['repost_user_id'].present? ? "repost-#{row['repost_user_id']}-#{post.id}" : "post-#{post.id}"
            }

            if row['repost_user_id'].present?
              data[:reposted_by] = row['repost_username']
              data[:reposted_by_id] = row['repost_user_id'].to_i
              data[:reposted_at] = row['feed_time']
              data[:repost_comment] = row['repost_comment'] if row['repost_comment'].present?
            end

            data
          end,
          meta: {
            current_page: page,
            total_pages: total_pages,
            total_count: total_count,
            per_page: per_page
          }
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
