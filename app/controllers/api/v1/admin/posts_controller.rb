module Api
  module V1
    module Admin
      class PostsController < BaseController
        # GET /api/v1/admin/posts
        def index
          @posts = Post.includes(:user, :primary_category)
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
          @post = Post.includes(:user, :primary_category, :categories, :post_images, :post_media).find(params[:id])

          render json: {
            post: admin_post_json(@post, detailed: true),
            engagement: post_engagement(@post),
            metadata: post_metadata(@post)
          }
        end

        # DELETE /api/v1/admin/posts/:id/remove
        def remove
          @post = Post.find(params[:id])

          # Log admin action
          log_admin_action('remove_post', @post)

          # Send notification to post owner
          # UserMailer.post_removed(@post.user, @post, params[:reason]).deliver_later

          @post.destroy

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
            total_likes: post.likes.count,
            total_comments: post.comments.count,
            total_reposts: post.reposts.count,
            total_bookmarks: post.bookmarks.count,
            engagement_rate: calculate_engagement_rate(post)
          }
        end

        def post_metadata(post)
          {
            has_images: post.post_images.any?,
            images_count: post.post_images.count,
            has_media: post.post_media.any?,
            media_count: post.post_media.count,
            total_categories: post.categories.count + 1 # +1 for primary category
          }
        end

        def calculate_engagement_rate(post)
          # Simple engagement rate: (likes + comments + reposts) / impressions
          # Since we don't track impressions, use a simple metric
          total_engagement = post.likes_count + post.comments_count + post.reposts_count
          (total_engagement.to_f / [post.user.stat.followers_count, 1].max * 100).round(2)
        end

        def log_admin_action(action, target)
          Rails.logger.info "[ADMIN] #{current_user.username} performed #{action} on post #{target.id}"
        end

        def pagination_meta(collection)
          {
            current_page: collection.current_page,
            total_pages: collection.total_pages,
            total_count: collection.total_count
          }
        end
      end
    end
  end
end
