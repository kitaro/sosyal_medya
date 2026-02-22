module Api
  module V1
    class CommentsController < ApplicationController
      # GET /api/v1/posts/:post_id/comments
      def index
        @post = Post.find_by_short_code_or_id!(params[:post_id])
        @comments = @post.comments
                        .joins(:user)
                        .where(users: { account_status: 'active' })
                        .includes(user: :user_profile)

        if current_user
          blocked_ids = current_user.blocked_user_ids
          @comments = @comments.where.not(user_id: blocked_ids) if blocked_ids.any?
        end

        @comments = @comments.recent
                        .page(params[:page])
                        .per(20)

        render json: {
          comments: @comments.map { |comment| serialize_comment_mini(comment) },
          meta: pagination_meta(@comments)
        }
      end

      # POST /api/v1/posts/:post_id/comments
      def create
        @post = Post.find_by_short_code_or_id!(params[:post_id])

        unless @post.user.account_status == 'active'
          render json: { error: 'Post not found' }, status: :not_found
          return
        end

        @comment = current_user.comments.build(comment_params.merge(post: @post))

        if @comment.save
          NotifyJob.perform_later(
            recipient_id: @post.user_id, actor_id: current_user.id,
            notifiable_type: 'Comment', notifiable_id: @comment.id, type: 'comment'
          )

          NotifyMentionsJob.perform_later(
            text: @comment.content, actor_id: current_user.id,
            notifiable_type: 'Comment', notifiable_id: @comment.id,
            exclude_user_ids: [@post.user_id]
          )

          render json: { comment: serialize_comment_mini(@comment) }, status: :created
        else
          render json: { errors: @comment.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # PATCH /api/v1/comments/:id
      def update
        @comment = Comment.find(params[:id])
        authorize @comment

        if @comment.update(comment_params)
          render json: { comment: serialize_comment_mini(@comment) }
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
    end
  end
end
