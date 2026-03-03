module Api
  module V1
    module Admin
      class HashtagsController < BaseController
        # GET /api/v1/admin/hashtags
        def index
          @hashtags = Hashtag.all

          if params[:search].present?
            escaped = ActiveRecord::Base.sanitize_sql_like(params[:search])
            @hashtags = @hashtags.where('name ILIKE ?', "%#{escaped}%")
          end

          @hashtags = case params[:sort_by]
                      when 'oldest' then @hashtags.order(created_at: :asc)
                      when 'most_posts' then @hashtags.order(posts_count: :desc)
                      when 'least_posts' then @hashtags.order(posts_count: :asc)
                      when 'name' then @hashtags.order(name: :asc)
                      else @hashtags.order(created_at: :desc)
                      end

          @hashtags = @hashtags.page(params[:page]).per(20)

          render json: {
            hashtags: @hashtags.map { |h| hashtag_json(h) },
            meta: pagination_meta(@hashtags)
          }
        end

        # GET /api/v1/admin/hashtags/stats
        def stats
          counts = ActiveRecord::Base.connection.select_one(<<~SQL).symbolize_keys
            SELECT
              COUNT(*) AS total,
              COALESCE(SUM(posts_count), 0) AS total_posts,
              COUNT(*) FILTER (WHERE posts_count = 0) AS unused
            FROM hashtags
          SQL

          top_hashtag = Hashtag.order(posts_count: :desc).first

          render json: {
            hashtags: counts,
            top_hashtag: top_hashtag ? { name: top_hashtag.name, posts_count: top_hashtag.posts_count } : nil
          }
        end

        # DELETE /api/v1/admin/hashtags/:id
        def destroy
          @hashtag = Hashtag.find(params[:id])

          log_admin_action('delete_hashtag', @hashtag)
          @hashtag.destroy!

          render json: { message: 'Hashtag deleted successfully' }
        end

        # DELETE /api/v1/admin/hashtags/bulk_delete
        def bulk_delete
          ids = params[:ids]
          return render(json: { error: 'No ids provided' }, status: :bad_request) if ids.blank?

          hashtags = Hashtag.where(id: ids)
          deleted_count = hashtags.count

          hashtags.find_each { |h| log_admin_action('delete_hashtag', h) }
          hashtags.destroy_all

          render json: { message: "#{deleted_count} hashtags deleted", deleted_count: deleted_count }
        end

        private

        def hashtag_json(hashtag)
          {
            id: hashtag.id,
            name: hashtag.name,
            posts_count: hashtag.posts_count,
            created_at: hashtag.created_at
          }
        end
      end
    end
  end
end
