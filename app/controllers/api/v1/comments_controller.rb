module Api
  module V1
    class CommentsController < ApplicationController
      # GET /api/v1/posts/:post_id/comments
      def index
        @post = Post.find_by_short_code_or_id!(params[:post_id])
        @comments = @post.comments
                        .includes(user: :user_profile)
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
        @post = Post.find_by_short_code_or_id!(params[:post_id])
        @comment = current_user.comments.build(comment_params.merge(post: @post))

        if @comment.save
          NotificationService.notify(
            recipient: @post.user,
            actor: current_user,
            notifiable: @comment,
            type: 'comment'
          )

          render json: { comment: comment_json(@comment) }, status: :created
        else
          render json: { errors: @comment.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # PATCH /api/v1/comments/:id
      def update
        @comment = Comment.find(params[:id])
        authorize @comment

        if @comment.update(comment_params)
          render json: { comment: comment_json(@comment) }
        else
          render json: { errors: @comment.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # DELETE /api/v1/comments/:id
      def destroy
        @comment = Comment.find(params[:id])
        authorize @comment

        @comment.destroy
        render json: { message: 'Comment deleted' }
      end

      private

      def comment_params
        params.require(:comment).permit(:content)
      end

      def comment_json(comment)
        data = {
          id: comment.id,
          content: comment.content,
          created_at: comment.created_at,
          user: serialize_user_mini(comment.user)
        }
        data[:is_owner] = (current_user&.id == comment.user_id) if current_user
        data[:is_edited] = comment.updated_at > comment.created_at + 1.second
        data
      end
    end
  end
end
