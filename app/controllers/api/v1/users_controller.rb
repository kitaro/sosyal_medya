module Api
  module V1
    class UsersController < ApplicationController
      include GeoLocatable
      include FeedQuery
      include PrivacyCheckable
      skip_before_action :authenticate_user!, only: [ :create, :show, :posts, :check_username, :check_email ]
      before_action :set_user, only: [ :show, :update, :posts ]

      # GET /api/v1/users/check_username?username=xxx
      def check_username
        username = params[:username].to_s.strip

        if username.length < 3 || username.length > 30
          return render json: { available: false, reason: "length" }
        end

        unless username.match?(/\A[a-zA-Z0-9_]+\z/)
          return render json: { available: false, reason: "format" }
        end

        if current_user && username.downcase == current_user.username.downcase
          return render json: { available: true }
        end

        if User.where("LOWER(username) = LOWER(?)", username).exists?
          return render json: { available: false, reason: "taken" }
        end

        if UsernameHistory.username_reserved?(username)
          if current_user.nil? || !UsernameHistory.reserved_by_user?(username, current_user.id)
            return render json: { available: false, reason: "reserved" }
          end
        end

        render json: { available: true }
      end

      # GET /api/v1/users/check_email?email=xxx
      def check_email
        email = params[:email].to_s.strip.downcase

        unless email.match?(URI::MailTo::EMAIL_REGEXP)
          return render json: { available: false, reason: "format" }
        end

        if current_user && email == current_user.email.downcase
          return render json: { available: true }
        end

        if User.where("LOWER(email) = LOWER(?)", email).exists?
          return render json: { available: false, reason: "taken" }
        end

        render json: { available: true }
      end

      # GET /api/v1/users/:id
      def show
        # Askıya alınmış hesap — sınırlı bilgi göster
        if @user.account_status == 'suspended'
          render json: {
            user: { id: @user.id, username: @user.username },
            is_suspended: true,
            is_following: false,
            follow_requested: false,
            is_private: false,
            is_restricted: false,
            profile: {
              full_name: @user.profile&.full_name,
              avatar_url: @user.profile&.avatar_url
            },
            stats: { posts_count: 0, followers_count: 0, following_count: 0 },
            categories: []
          }
          return
        end

        is_own = current_user&.id == @user.id
        is_follower = !is_own && current_user&.following?(@user)
        is_private = @user.private_account?
        is_blocked = !is_own && current_user&.blocked?(@user) || false
        blocked_between = !is_own && current_user&.any_block_between?(@user) || false
        restricted = (is_private && !is_own && !is_follower) || blocked_between

        response = {
          user: serialize_user_full(@user, include_email: is_own),
          is_following: current_user&.following?(@user),
          follow_requested: current_user&.follow_requested?(@user),
          is_private: is_private,
          is_restricted: restricted,
          is_blocked: is_blocked
        }

        if restricted
          # Private profil — sadece temel bilgiler
          response[:profile] = {
            full_name: @user.profile.full_name,
            avatar_url: @user.profile.avatar_url,
            cover_photo_url: @user.profile.cover_photo_url
          }
          response[:stats] = {
            posts_count: 0,
            followers_count: @user.stat.followers_count,
            following_count: 0
          }
          response[:categories] = []
        else
          stats = @user.stat.as_json

          posted_category_ids = @user.posts.distinct.pluck(:primary_category_id).compact
          user_categories = Category.where(id: posted_category_ids)
                                    .or(Category.where(user_id: @user.id))
                                    .order(posts_count: :desc)

          unless is_own
            user_categories = user_categories.where("is_public = ? OR user_id IS NULL", true)
          end

          response[:profile] = @user.profile
          response[:stats] = stats
          response[:categories] = user_categories.map { |c| serialize_category(c) }

          if is_own
            response[:username_change_info] = @user.username_change_info.merge(
              history: @user.username_histories.recent_first.limit(5).map do |h|
                { old_username: h.old_username, new_username: h.new_username, changed_at: h.changed_at }
              end
            )
          end
        end

        render json: response
      end

      # POST /api/v1/users (Registration)
      def create
        @user = User.new(user_params)

        if @user.save
          # Create email verification token
          _record, _raw_token = UserToken.create_email_verification!(@user,
            ip_address: request.remote_ip,
            country: get_country_from_ip(request.remote_ip)
          )

          render json: {
            message: I18n.t('verification.user_created'),
            user: serialize_user_full(@user, include_email: true)
          }, status: :created
        else
          render json: { errors: @user.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # PATCH /api/v1/users/:id
      def update
        authorize @user

        # Kullanici adi degisikligi
        if params[:user]&.key?(:username)
          new_username = params[:user][:username]

          unless @user.can_change_username?
            return render json: {
              error: "Username can only be changed once every 30 days",
              next_change_date: @user.next_username_change_date
            }, status: :unprocessable_entity
          end

          @user.change_username!(new_username, ip_address: request.remote_ip)
          return render json: {
            user: serialize_user_full(@user, include_email: true),
            profile: @user.profile,
            username_change_info: @user.username_change_info,
            message: "Username changed successfully"
          }
        end

        # Profil guncelleme
        if @user.profile.update(profile_params)
          render json: { user: serialize_user_full(@user, include_email: true), profile: @user.profile, username_change_info: @user.username_change_info }
        else
          render json: { errors: @user.profile.errors.full_messages }, status: :unprocessable_entity
        end
      rescue ActiveRecord::RecordInvalid => e
        render json: { errors: e.record.errors.full_messages }, status: :unprocessable_entity
      end

      # GET /api/v1/users/:id/followers
      def followers
        @user = User.find_by_username_or_id!(params[:id])
        return render json: { error: "User not found" }, status: :not_found unless %w[active suspended].include?(@user.account_status)
        return render json: { followers: [], total: 0, meta: raw_pagination_meta(1, 20, 0) } if @user.account_status == 'suspended'

        return if private_profile_restricted?(@user)

        @followers = @user.followers
                          .where(followships: { status: "accepted" })
                          .includes(:user_profile)
                          .order("followships.created_at DESC")
                          .page(params[:page])
                          .per(20)

        render json: {
          followers: serialize_users_with_follow_status(@followers),
          total: @user.stat.followers_count,
          meta: pagination_meta(@followers)
        }
      end

      # GET /api/v1/users/:id/following
      def following
        @user = User.find_by_username_or_id!(params[:id])
        return render json: { error: "User not found" }, status: :not_found unless %w[active suspended].include?(@user.account_status)
        return render json: { following: [], total: 0, meta: raw_pagination_meta(1, 20, 0) } if @user.account_status == 'suspended'

        return if private_profile_restricted?(@user)

        @following = @user.following
                          .where(followships: { status: "accepted" })
                          .includes(:user_profile)
                          .order("followships.created_at DESC")
                          .page(params[:page])
                          .per(20)

        render json: {
          following: serialize_users_with_follow_status(@following),
          total: @user.stat.following_count,
          meta: pagination_meta(@following)
        }
      end

      # GET /api/v1/users/:id/posts
      def posts
        if @user.account_status == 'suspended'
          return render json: { posts: [], meta: raw_pagination_meta(1, 20, 0) }
        end

        if @user.private_account? && current_user&.id != @user.id && !current_user&.following?(@user)
          return render json: { posts: [], meta: raw_pagination_meta(1, 20, 0), restricted: true }
        end


        page, per_page = sanitize_feed_params
        user_id = @user.id.to_i

        visibility_condition = if current_user&.id == @user.id
                                 case params[:visibility]
                                 when 'followers' then "posts.visibility = 'followers'"
                                 when 'private'   then "posts.visibility = 'private'"
                                 else "1=1"
                                 end
                               elsif current_user&.following?(@user)
                                 "posts.visibility IN ('public', 'followers')"
                               else
                                 "posts.visibility = 'public'"
                               end

        regular_sql = build_regular_posts_sql(user_id: user_id, visibility_condition: visibility_condition)
        repost_sql = build_repost_sql(user_ids: [user_id])

        received_bookmarks_sql = sanitize_feed_sql(<<~SQL, user_id)
          SELECT posts.id AS post_id, posts.created_at AS feed_time,
                 NULL::integer AS repost_user_id, NULL::varchar AS repost_username,
                 NULL::text AS repost_comment,
                 COUNT(bookmarks.id) AS bookmarks_received_count
          FROM posts
          INNER JOIN bookmarks ON bookmarks.post_id = posts.id
          WHERE posts.user_id = ? AND posts.deleted_at IS NULL
          GROUP BY posts.id, posts.created_at
        SQL

        source_sql = case params[:type]
                     when 'received_bookmarks'
                       unless current_user&.id == @user.id
                         render json: { posts: [], meta: raw_pagination_meta(1, per_page, 0) }
                         return
                       end
                       received_bookmarks_sql
                     when 'reposts' then repost_sql
                     when 'posts'   then regular_sql
                     else "(#{regular_sql}) UNION ALL (#{repost_sql})"
                     end

        order = params[:type] == 'received_bookmarks' ? 'bookmarks_received_count DESC' : 'feed_time DESC'
        feed_rows, has_next_page = execute_feed_query(source_sql, page: page, per_page: per_page, order: order)

        post_ids, posts_map = load_posts_from_feed_rows(feed_rows)
        liked_ids, bookmarked_ids, reposted_ids = preload_current_user_state_from_ids(post_ids, current_user)
        comments_map = preload_preview_comments(post_ids)
        following_ids_set = preload_following_ids(current_user)
        broken_urls = preload_broken_urls(posts_map.values)

        serialized_posts = feed_rows.filter_map do |row|
          post = posts_map[row['post_id']]
          next unless post
          next if post.deleted? && row['repost_user_id'].blank?
          entry = serialize_feed_row(post, row, liked_ids: liked_ids, bookmarked_ids: bookmarked_ids,
                            reposted_ids: reposted_ids, following_ids: following_ids_set,
                            preview_comments_map: comments_map, broken_url_set: broken_urls)
          entry[:bookmarks_received_count] = row['bookmarks_received_count'].to_i if row['bookmarks_received_count']
          entry
        end

        # Sayfa 1'de pinned post'u en üste al (sadece posts veya default tab)
        if page == 1 && !%w[reposts received_bookmarks].include?(params[:type].to_s)
          pinned_post = Post.where(user_id: user_id).where.not(pinned_at: nil)
                            .includes(:primary_category, :categories, :post_images, :post_media, user: :user_profile)
                            .first
          if pinned_post
            # Listede zaten varsa kaldır
            serialized_posts.reject! { |p| p[:id] == pinned_post.id && p[:feed_item_key]&.start_with?('post-') }
            # Pinned post'u serialize edip başa ekle
            pinned_liked, pinned_bookmarked, pinned_reposted = preload_current_user_state_from_ids([pinned_post.id], current_user)
            pinned_comments = preload_preview_comments([pinned_post.id])
            pinned_row = { 'post_id' => pinned_post.id, 'feed_time' => pinned_post.created_at, 'repost_user_id' => nil }
            pinned_entry = serialize_feed_row(pinned_post, pinned_row, liked_ids: pinned_liked, bookmarked_ids: pinned_bookmarked,
                                             reposted_ids: pinned_reposted, following_ids: following_ids_set,
                                             preview_comments_map: pinned_comments)
            serialized_posts.unshift(pinned_entry)
          end
        end

        render json: {
          posts: serialized_posts,
          meta: feed_pagination_meta(page, per_page, has_next_page)
        }
      end

      private

      def serialize_users_with_follow_status(users)
        if current_user
          following_ids = current_user.followships_as_follower.accepted.where(followed_id: users.map(&:id)).pluck(:followed_id).to_set
          pending_ids = current_user.followships_as_follower.pending.where(followed_id: users.map(&:id)).pluck(:followed_id).to_set
        end

        users.map do |u|
          data = serialize_user_full(u)
          data[:is_following] = current_user ? following_ids.include?(u.id) : false
          data[:follow_requested] = current_user ? pending_ids.include?(u.id) : false
          data
        end
      end

      def set_user
        @user = User.includes(:user_profile, :user_stat, :user_preference).find_by_username_or_id!(params[:id])
        render json: { error: "User not found" }, status: :not_found if @user.account_status == 'deleted'
      end

      def user_params
        params.require(:user).permit(:email, :username, :password, :password_confirmation)
      end

      def profile_params
        params.require(:profile).permit(:full_name, :bio, :motto, :avatar_url, :cover_photo_url, :website, :birth_date, :gender, :country, :city)
      end
    end
  end
end
