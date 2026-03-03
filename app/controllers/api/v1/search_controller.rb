module Api
  module V1
    class SearchController < ApplicationController
      skip_before_action :authenticate_user!, only: [:index, :users, :posts, :categories, :hashtags]

      # GET /api/v1/search?q=query
      def index
        query = params[:q].to_s.strip.first(100)

        if query.blank?
          render json: { users: [], posts: [], categories: [], hashtags: [] }
          return
        end

        @users = User.where(account_status: 'active')
                    .where("to_tsvector('simple', coalesce(username, '')) @@ plainto_tsquery('simple', ?)", query)
                    .includes(:user_profile, :user_stat, :user_preference)

        @posts = Post.visible_to_public
                    .where("search_vector @@ plainto_tsquery('simple', ?)", query)
                    .includes(:primary_category, :categories, :post_images, :post_media, user: :user_profile)

        if current_user
          blocked_ids = current_user.blocked_user_ids
          if blocked_ids.any?
            @users = @users.where.not(id: blocked_ids)
            @posts = @posts.where.not(user_id: blocked_ids)
          end
        end

        @users = @users.limit(5)
        @posts = @posts.recent.limit(10)

        escaped_query = ActiveRecord::Base.sanitize_sql_like(query)
        @categories = Category.where('name ILIKE ?', "%#{escaped_query}%")
                             .order(posts_count: :desc)
                             .limit(5)

        @hashtags = Hashtag.where('name ILIKE ?', "%#{escaped_query.downcase(:turkic)}%")
                           .order(posts_count: :desc)
                           .limit(5)

        render json: {
          users: @users.map { |u| serialize_user_card(u) },
          posts: @posts.map { |p| serialize_post(p, include_category: true, include_media: true) },
          categories: @categories.map { |c| serialize_category(c, detailed: true) },
          hashtags: @hashtags.map { |h| serialize_hashtag(h) }
        }
      end

      # GET /api/v1/search/users?q=query&sort=relevant|followers
      def users
        query = params[:q].to_s.strip.first(100)

        @users = User.where(account_status: 'active')
                    .joins(:user_profile).includes(:user_profile, :user_stat, :user_preference)

        if query.present?
          @users = @users.where(
            "to_tsvector('simple', coalesce(users.username, '')) @@ plainto_tsquery('simple', :q) OR " \
            "to_tsvector('simple', coalesce(user_profiles.full_name, '')) @@ plainto_tsquery('simple', :q)",
            q: query
          )
        end

        if current_user
          blocked_ids = current_user.blocked_user_ids
          @users = @users.where.not(id: blocked_ids) if blocked_ids.any?
        end

        if params[:sort] == 'followers'
          @users = @users.joins(:user_stat).order('user_stats.followers_count DESC')
        end

        @users = @users.page(params[:page]).per(20)

        render json: {
          users: @users.map { |u| serialize_user_card(u) },
          meta: pagination_meta(@users)
        }
      end

      # GET /api/v1/search/posts?q=query&sort=recent|popular&category_id=1&date_from=2026-01-01&date_to=2026-02-01
      def posts
        query = params[:q].to_s.strip.first(100)

        @posts = Post.visible_to_public

        if current_user
          blocked_ids = current_user.blocked_user_ids
          @posts = @posts.where.not(user_id: blocked_ids) if blocked_ids.any?
        end

        @posts = @posts.where("search_vector @@ plainto_tsquery('simple', ?)", query) if query.present?
        @posts = @posts.where(primary_category_id: params[:category_id]) if params[:category_id].present?

        if params[:date_from].present? && (date_from = safe_parse_date(params[:date_from]))
          @posts = @posts.where('posts.created_at >= ?', date_from.beginning_of_day)
        end
        if params[:date_to].present? && (date_to = safe_parse_date(params[:date_to]))
          @posts = @posts.where('posts.created_at <= ?', date_to.end_of_day)
        end

        @posts = params[:sort] == 'popular' ? @posts.engagement_score : @posts.recent
        @posts = @posts.includes(:primary_category, :categories, :post_images, :post_media, user: :user_profile)
                      .page(params[:page])
                      .per(20)

        render json: {
          posts: @posts.map { |p| serialize_post(p, include_category: true, include_media: true) },
          meta: pagination_meta(@posts)
        }
      end

      # GET /api/v1/search/categories?q=query&type=system|user|all
      def categories
        query = params[:q].to_s.strip.first(100)

        @categories = Category.where('user_id IS NULL OR is_public = ?', true)

        if query.present?
          escaped_q = ActiveRecord::Base.sanitize_sql_like(query)
          @categories = @categories.where('name ILIKE ? OR description ILIKE ?', "%#{escaped_q}%", "%#{escaped_q}%")
        end

        case params[:type]
        when 'system'
          @categories = @categories.system
        when 'user'
          @categories = @categories.user_created.public_categories
        end

        @categories = @categories.order(posts_count: :desc)
                                .includes(:user)
                                .page(params[:page])
                                .per(20)

        render json: {
          categories: @categories.map { |c| serialize_category(c, detailed: true) },
          meta: pagination_meta(@categories)
        }
      end

      # GET /api/v1/search/hashtags?q=query
      def hashtags
        query = params[:q].to_s.strip.first(100)

        @hashtags = Hashtag.all

        if query.present?
          escaped_q = ActiveRecord::Base.sanitize_sql_like(query)
          @hashtags = @hashtags.where('name ILIKE ?', "%#{escaped_q.downcase(:turkic)}%")
        end

        @hashtags = @hashtags.order(posts_count: :desc)
                             .page(params[:page])
                             .per(20)

        render json: {
          hashtags: @hashtags.map { |h| serialize_hashtag(h) },
          meta: pagination_meta(@hashtags)
        }
      end

      private

      def safe_parse_date(str)
        Date.parse(str)
      rescue ArgumentError, TypeError
        nil
      end
    end
  end
end
