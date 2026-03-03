module Api
  module V1
    module Admin
      class PostsController < BaseController
        # GET /api/v1/admin/posts
        def index
          @posts = Post.with_deleted.includes(:user, :primary_category, :categories)

          # Filters
          if params[:visibility].present? && %w[public followers private].include?(params[:visibility])
            @posts = @posts.where(visibility: params[:visibility])
          end
          @posts = @posts.where(user_id: params[:user_id]) if params[:user_id].present?
          @posts = @posts.where(primary_category_id: params[:category_id]) if params[:category_id].present?
          if params[:search].present?
            escaped = ActiveRecord::Base.sanitize_sql_like(params[:search])
            @posts = @posts.where('content ILIKE ?', "%#{escaped}%")
          end
          if params[:date_from].present? && (date = safe_parse_date(params[:date_from]))
            @posts = @posts.where('posts.created_at >= ?', date.beginning_of_day)
          end
          if params[:date_to].present? && (date = safe_parse_date(params[:date_to]))
            @posts = @posts.where('posts.created_at <= ?', date.end_of_day)
          end

          # Sorting
          @posts = case params[:sort_by]
                   when 'oldest'       then @posts.order(created_at: :asc)
                   when 'most_liked'   then @posts.order(likes_count: :desc, created_at: :desc)
                   when 'most_commented' then @posts.order(comments_count: :desc, created_at: :desc)
                   when 'most_viewed'  then @posts.order(views_count: :desc, created_at: :desc)
                   when 'most_engagement' then @posts.order(Arel.sql('(likes_count + comments_count * 2 + reposts_count * 3) DESC, created_at DESC'))
                   else @posts.order(created_at: :desc) # newest (default)
                   end

          @posts = @posts.page(params[:page]).per(20)

          render json: {
            posts: @posts.map { |p| admin_post_json(p) },
            meta: pagination_meta(@posts)
          }
        end

        # GET /api/v1/admin/posts/:id
        def show
          @post = Post.with_deleted.includes(:primary_category, :categories, :post_images, :post_media, :bookmarks, user: :user_stat).find(params[:id])

          reports_count = Report.where(reportable: @post).count
          pending_reports = Report.where(reportable: @post, status: 'pending').count

          render json: {
            post: admin_post_json(@post, detailed: true),
            engagement: post_engagement(@post),
            metadata: post_metadata(@post),
            reports: { total: reports_count, pending: pending_reports }
          }
        end

        # GET /api/v1/admin/posts/stats
        def stats
          post_counts = ActiveRecord::Base.connection.select_one(<<~SQL).symbolize_keys
            SELECT
              COUNT(*) AS total,
              COUNT(*) FILTER (WHERE visibility = 'public') AS public,
              COUNT(*) FILTER (WHERE visibility = 'followers') AS followers_only,
              COUNT(*) FILTER (WHERE visibility = 'private') AS private
            FROM posts
          SQL

          engagement = ActiveRecord::Base.connection.select_one(<<~SQL)
            SELECT
              (SELECT COUNT(*) FROM likes) AS total_likes,
              (SELECT COUNT(*) FROM comments) AS total_comments,
              (SELECT COUNT(*) FROM reposts) AS total_reposts,
              (SELECT COUNT(*) FROM bookmarks) AS total_bookmarks,
              (SELECT COALESCE(SUM(views_count), 0) FROM posts) AS total_views
          SQL

          total_posts = post_counts[:total].to_i
          total_likes = engagement['total_likes'].to_i
          total_comments = engagement['total_comments'].to_i

          render json: {
            posts: post_counts,
            engagement: {
              total_likes: total_likes,
              total_comments: total_comments,
              total_reposts: engagement['total_reposts'].to_i,
              total_views: engagement['total_views'].to_i,
              total_bookmarks: engagement['total_bookmarks'].to_i,
              avg_likes_per_post: total_posts > 0 ? (total_likes.to_f / total_posts).round(2) : 0,
              avg_comments_per_post: total_posts > 0 ? (total_comments.to_f / total_posts).round(2) : 0
            }
          }
        end

        # GET /api/v1/admin/posts/:id/comments
        def comments
          @post = Post.with_deleted.find(params[:id])
          @comments = @post.comments
                          .includes(user: :user_profile)
                          .order(created_at: :desc)
                          .page(params[:page])
                          .per(20)

          report_counts = Report.where(reportable_type: 'Comment', reportable_id: @comments.map(&:id))
                                .group(:reportable_id).count

          render json: {
            comments: @comments.map { |c| admin_comment_json(c).merge(reports_count: report_counts[c.id] || 0) },
            meta: pagination_meta(@comments)
          }
        end

        # GET /api/v1/admin/posts/:id/reposts
        def reposts
          @post = Post.with_deleted.find(params[:id])
          @reposts = @post.reposts
                         .includes(user: :user_profile)
                         .order(created_at: :desc)
                         .page(params[:page])
                         .per(20)

          report_counts = Report.where(reportable_type: 'Repost', reportable_id: @reposts.map(&:id))
                                .group(:reportable_id).count

          render json: {
            reposts: @reposts.map { |r| admin_repost_json(r).merge(reports_count: report_counts[r.id] || 0) },
            meta: pagination_meta(@reposts)
          }
        end

        # GET /api/v1/admin/posts/:id/reports
        def reports
          @post = Post.with_deleted.find(params[:id])
          @reports = Report.where(reportable: @post)
                          .includes(:reporter, :resolved_by)
                          .order(created_at: :desc)
                          .page(params[:page])
                          .per(20)

          render json: {
            reports: @reports.map { |r| admin_report_json(r) },
            meta: pagination_meta(@reports)
          }
        end

        # DELETE /api/v1/admin/posts/:id/remove
        def remove
          @post = Post.with_deleted.find(params[:id])

          # Log admin action
          log_admin_action('remove_post', @post)

          NotificationService.notify_reposters(post: @post, actor: current_user, type: 'post_deleted') if @post.reposts.exists?

          @post.soft_delete!

          render json: { message: 'Post removed successfully' }
        end

        # POST /api/v1/admin/posts/:id/restore
        def restore
          @post = Post.with_deleted.find(params[:id])

          unless @post.deleted?
            render json: { error: 'Post is not deleted' }, status: :unprocessable_entity
            return
          end

          log_admin_action('restore_post', @post)
          @post.update_columns(deleted_at: nil)

          render json: { message: 'Post restored successfully', post: admin_post_json(@post.reload) }
        end

        # DELETE /api/v1/admin/posts/bulk_remove
        def bulk_remove
          ids = params[:ids]
          return render(json: { error: 'No IDs provided' }, status: :bad_request) if ids.blank?
          return render(json: { error: 'ids must be an array' }, status: :bad_request) unless ids.is_a?(Array)
          return render(json: { error: 'Maximum 100 posts at once' }, status: :bad_request) if ids.size > 100

          posts = Post.with_deleted.includes(user: :user_stat).where(id: ids)
          removed_count = 0

          ActiveRecord::Base.transaction do
            posts.each do |post|
              log_admin_action('remove_post', post)
              post.soft_delete!
              removed_count += 1
            end
          end

          render json: { message: "#{removed_count} posts removed successfully", removed_count: removed_count }
        end

        # DELETE /api/v1/admin/comments/:id
        def remove_comment
          @comment = Comment.find(params[:id])
          post = @comment.post

          log_admin_action('remove_comment', @comment)

          ActiveRecord::Base.transaction do
            @comment.destroy!
            post&.update_columns(comments_count: post.comments.count)
          end

          render json: { message: 'Comment removed successfully' }
        end

        # PATCH /api/v1/admin/posts/:id
        def update
          @post = Post.includes(:user, :primary_category, :categories).find(params[:id])

          if @post.update(admin_post_params)
            log_admin_action('update_post', @post)

            render json: {
              message: 'Post updated successfully',
              post: admin_post_json(@post)
            }
          else
            render json: { errors: @post.errors.full_messages }, status: :unprocessable_entity
          end
        end

        private

        def admin_post_params
          params.require(:post).permit(:content, :visibility, :primary_category_id)
        end

        def admin_post_json(post, detailed: false)
          data = {
            id: post.id,
            short_code: post.short_code,
            content: post.content.truncate(200),
            visibility: post.visibility,
            likes_count: post.likes_count,
            comments_count: post.comments_count,
            reposts_count: post.reposts_count,
            views_count: post.views_count,
            is_deleted: post.deleted?,
            pinned_at: post.pinned_at,
            created_at: post.created_at,
            user: {
              id: post.user.id,
              username: post.user.username,
              email: post.user.email
            },
            category: {
              id: post.primary_category.id,
              name: post.primary_category.name,
              system: post.primary_category.system_category?
            },
            additional_categories: post.categories.map { |c| { id: c.id, name: c.name, system: c.system_category? } }
          }

          if detailed
            data[:full_content] = post.content
            data[:images] = post.post_images.map { |img| { url: img.image_url } }
            data[:media] = post.post_media.map { |m| { type: m.media_type, url: m.media_url, data: m.media_data } }
            data[:additional_categories] = post.categories.map { |c| { id: c.id, name: c.name, system: c.system_category? } }

            link_media = post.post_media.find { |m| m.link? }
            if link_media
              data[:link_preview] = (link_media.media_data || {}).merge('url' => link_media.media_url)
            end
          end

          data
        end

        def post_engagement(post)
          {
            total_likes: post.likes_count,
            total_comments: post.comments_count,
            total_reposts: post.reposts_count,
            total_views: post.views_count,
            total_bookmarks: post.bookmarks.size,
            engagement_rate: calculate_engagement_rate(post)
          }
        end

        def post_metadata(post)
          images = post.post_images
          media = post.post_media
          {
            has_images: images.any?,
            images_count: images.size,
            has_media: media.any?,
            media_count: media.size,
            total_categories: post.categories.size + 1
          }
        end

        def admin_repost_json(repost)
          {
            id: repost.id,
            comment: repost.comment,
            user: {
              id: repost.user.id,
              username: repost.user.username,
              email: repost.user.email
            },
            created_at: repost.created_at
          }
        end

        def admin_comment_json(comment)
          {
            id: comment.id,
            body: comment.content,
            user: {
              id: comment.user.id,
              username: comment.user.username,
              email: comment.user.email
            },
            created_at: comment.created_at
          }
        end

        def admin_report_json(report)
          {
            id: report.id,
            reason: report.reason,
            status: report.status,
            reporter: {
              id: report.reporter.id,
              username: report.reporter.username
            },
            admin_note: report.admin_note,
            resolved_at: report.resolved_at,
            resolved_by: report.resolved_by ? { id: report.resolved_by.id, username: report.resolved_by.username } : nil,
            created_at: report.created_at
          }
        end

        def calculate_engagement_rate(post)
          # Simple engagement rate: (likes + comments + reposts) / impressions
          # Since we don't track impressions, use a simple metric
          total_engagement = post.likes_count + post.comments_count + post.reposts_count
          (total_engagement.to_f / [post.user.stat.followers_count, 1].max * 100).round(2)
        end

      end
    end
  end
end
