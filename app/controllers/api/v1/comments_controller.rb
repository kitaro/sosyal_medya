module Api
  module V1
    class CommentsController < ApplicationController
      # GET /api/v1/posts/:post_id/comments
      def index
        @post = Post.find(params[:post_id])
        @comments = @post.comments
                        .includes(:user)
                        .recent
                        .page(params[:page])
                        .per(20)

        render json: {
          comments: @comments.map { |comment| comment_json(comment) },
          meta: pagination_meta(@comments)
        }
      end

      # POST /api/v1/posts/:post_id/comments
      def create
        @post = Post.find(params[:post_id])
        @comment = current_user.comments.build(comment_params.merge(post: @post))

        if @comment.save
          # Create notification
          unless @post.user == current_user
            Notification.create!(
              recipient: @post.user,
              actor: current_user,
              notifiable: @comment,
              notification_type: 'comment',
              content: "#{current_user.username} commented on your post"
            )
          end

          render json: { comment: comment_json(@comment) }, status: :created
        else
          render json: { errors: @comment.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # DELETE /api/v1/comments/:id
      def destroy
        @comment = Comment.find(params[:id])
        
        unless current_user == @comment.user || current_user == @comment.post.user
          render json: { error: 'Unauthorized' }, status: :unauthorized
          return
        end

        @comment.destroy
        render json: { message: 'Comment deleted' }
      end

      private

      def comment_params
        params.require(:comment).permit(:content)
      end

      def comment_json(comment)
        {
          id: comment.id,
          content: comment.content,
          created_at: comment.created_at,
          user: {
            id: comment.user.id,
            username: comment.user.username,
            avatar_url: comment.user.profile.avatar_url
          }
        }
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
