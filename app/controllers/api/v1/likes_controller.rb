module Api
  module V1
    class LikesController < ApplicationController
      # POST /api/v1/posts/:post_id/like
      def create
        @post = Post.find(params[:post_id])
        @like = current_user.likes.build(post: @post)

        if @like.save
          # Create notification
          unless @post.user == current_user
            Notification.create!(
              recipient: @post.user,
              actor: current_user,
              notifiable: @like,
              notification_type: 'like',
              content: "#{current_user.username} liked your post"
            )
          end

          render json: { message: 'Post liked', likes_count: @post.likes_count }, status: :created
        else
          render json: { error: 'Already liked' }, status: :unprocessable_entity
        end
      end

      # DELETE /api/v1/posts/:post_id/like
      def destroy
        @post = Post.find(params[:post_id])
        @like = current_user.likes.find_by!(post: @post)

        @like.destroy
        render json: { message: 'Post unliked', likes_count: @post.likes_count }
      end
    end
  end
end
