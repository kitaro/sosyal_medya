module Api
  module V1
    class RepostsController < ApplicationController
      # POST /api/v1/posts/:id/repost
      def create
        @post = Post.find_by_short_code_or_id!(params[:id])
        @repost = current_user.reposts.build(
          original_post: @post,
          comment: params[:comment]
        )

        if @repost.save
          type = @repost.comment.present? ? 'repost_comment' : 'repost'
          NotificationService.notify(
            recipient: @post.user,
            actor: current_user,
            notifiable: @repost,
            type: type
          )

          render json: {
            message: 'Post reposted',
            repost: repost_json(@repost),
            repost_id: @repost.id,
            reposts_count: @post.reload.reposts_count
          }, status: :created
        else
          render json: { errors: @repost.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # DELETE /api/v1/reposts/:id
      def destroy
        @repost = current_user.reposts.find(params[:id])
        post = @repost.original_post
        @repost.destroy

        render json: { message: 'Repost deleted', reposts_count: post.reload.reposts_count }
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
