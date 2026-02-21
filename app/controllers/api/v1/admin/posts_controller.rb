module Api
  module V1
    module Admin
      class PostsController < BaseController
        # GET /api/v1/admin/posts
        def index
          @posts = Post.with_deleted.includes(:user, :primary_category)
                      .order(created_at: :desc)
                      .page(params[:page])
                      .per(50)

          # Filters
          @posts = @posts.where(visibility: params[:visibility]) if params[:visibility].present?
          @posts = @posts.where(user_id: params[:user_id]) if params[:user_id].present?
          @posts = @posts.where('content ILIKE ?', "%#{params[:search]}%") if params[:search].present?

          render json: {
            posts: @posts.map { |p| admin_post_json(p) },
            meta: pagination_meta(@posts)
          }
        end

        # GET /api/v1/admin/posts/:id
        def show
          @post = Post.with_deleted.includes(:primary_category, :categories, :post_images, :post_media, user: :user_stat).find(params[:id])

          render json: {
            post: admin_post_json(@post, detailed: true),
            engagement: post_engagement(@post),
            metadata: post_metadata(@post)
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

        # PATCH /api/v1/admin/posts/:id
        def update
          @post = Post.find(params[:id])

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
            content: post.content.truncate(200),
            visibility: post.visibility,
            likes_count: post.likes_count,
            comments_count: post.comments_count,
            reposts_count: post.reposts_count,
            created_at: post.created_at,
            user: {
              id: post.user.id,
              username: post.user.username,
              email: post.user.email
            },
            category: {
              id: post.primary_category.id,
              name: post.primary_category.name
            }
          }

          if detailed
            data[:full_content] = post.content
            data[:images] = post.post_images.map { |img| { url: img.image_url } }
            data[:media] = post.post_media.map { |m| { type: m.media_type, url: m.media_url } }
            data[:additional_categories] = post.categories.map { |c| { id: c.id, name: c.name } }
          end

          data
        end

        def post_engagement(post)
          {
            total_likes: post.likes_count,
            total_comments: post.comments_count,
            total_reposts: post.reposts_count,
            total_bookmarks: post.bookmarks.count,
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
