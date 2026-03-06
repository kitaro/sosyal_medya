module Api
  module V1
    class RepostsController < ApplicationController
      include PostSerializer

      skip_before_action :authenticate_user!, only: [:show]

      # GET /api/v1/reposts/:id
      def show
        @repost = Repost.includes(user: [:user_profile, :user_preference], original_post: [:primary_category, :categories, :post_images, :post_media, user: [:user_profile, :user_preference]])
                        .find(params[:id])
        post = @repost.original_post

        unless @repost.user.account_status == 'active' && post.user.account_status == 'active'
          render json: { error: 'Post not found' }, status: :not_found
          return
        end

        unless post.visible_to?(current_user)
          render json: { error: 'Post not accessible' }, status: :forbidden
          return
        end

        render json: {
          repost: {
            id: @repost.id,
            comment: @repost.comment,
            created_at: @repost.created_at,
            user: serialize_user_mini(@repost.user),
            original_post: serialize_post(post,
              include_visibility: true,
              include_reposts_count: true,
              include_category: true,
              include_media: true,
              include_all_categories: true,
              include_current_user_state: true
            )
          }
        }
      end

      # POST /api/v1/posts/:id/repost
      def create
        @post = Post.find_by_short_code_or_id!(params[:id])

        unless @post.user.account_status == 'active'
          render json: { error: 'Post not found' }, status: :not_found
          return
        end

        @repost = current_user.reposts.build(
          original_post: @post,
          comment: params[:comment]
        )

        if @repost.save
          type = @repost.comment.present? ? 'repost_comment' : 'repost'
          NotifyJob.perform_later(
            recipient_id: @post.user_id, actor_id: current_user.id,
            notifiable_type: 'Repost', notifiable_id: @repost.id, type: type
          )

          render json: {
            message: 'Post reposted',
            repost: repost_json(@repost),
            repost_id: @repost.id,
            reposts_count: @post.reposts_count + 1
          }, status: :created
        else
          render json: { errors: @repost.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # PATCH /api/v1/reposts/:id
      def update
        @repost = current_user.reposts.find(params[:id])
        @repost.update!(comment: params[:comment].to_s.strip.presence)

        render json: {
          message: 'Repost updated',
          repost: repost_json(@repost)
        }
      end

      # DELETE /api/v1/reposts/:id
      def destroy
        @repost = current_user.reposts.find(params[:id])
        post = @repost.original_post
        @repost.destroy

        render json: { message: 'Repost deleted', reposts_count: post.reposts_count - 1 }
      end

      private

      def repost_json(repost)
        {
          id: repost.id,
          comment: repost.comment,
          created_at: repost.created_at,
          original_post: {
            id: repost.original_post.id,
            content: repost.original_post.content
          }
        }
      end
    end
  end
end
