module Api
  module V1
    class RepostsController < ApplicationController
      # POST /api/v1/posts/:post_id/repost
      def create
        @post = Post.find(params[:post_id])
        @repost = current_user.reposts.build(
          original_post: @post,
          comment: params[:comment]
        )

        if @repost.save
          # Create notification
          unless @post.user == current_user
            Notification.create!(
              recipient: @post.user,
              actor: current_user,
              notifiable: @repost,
              notification_type: 'repost',
              content: @repost.comment.present? ? 
                       "#{current_user.username} reposted your post with a comment" :
                       "#{current_user.username} reposted your post"
            )
          end

          render json: {
            message: 'Post reposted',
            repost: repost_json(@repost)
          }, status: :created
        else
          render json: { errors: @repost.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # DELETE /api/v1/reposts/:id
      def destroy
        @repost = current_user.reposts.find(params[:id])
        @repost.destroy

        render json: { message: 'Repost deleted' }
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
