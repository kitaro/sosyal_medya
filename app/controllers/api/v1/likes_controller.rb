module Api
  module V1
    class LikesController < ApplicationController
      # POST /api/v1/posts/:id/like
      def create
        @post = Post.find_by_short_code_or_id!(params[:id])

        unless @post.user.account_status == 'active'
          render json: { error: 'Post not found' }, status: :not_found
          return
        end

        @like = current_user.likes.build(post: @post)

        if @like.save
          NotifyJob.perform_later(
            recipient_id: @post.user_id, actor_id: current_user.id,
            notifiable_type: 'Like', notifiable_id: @like.id, type: 'like'
          )

          render json: { message: 'Post liked', likes_count: @post.reload.likes_count }, status: :created
        else
          render json: { error: 'Already liked' }, status: :unprocessable_entity
        end
      end

      # DELETE /api/v1/posts/:id/like
      def destroy
        @post = Post.find_by_short_code_or_id!(params[:id])
        @like = current_user.likes.find_by!(post: @post)

        @like.destroy
        render json: { message: 'Post unliked', likes_count: @post.reload.likes_count }
      end
    end
  end
end
