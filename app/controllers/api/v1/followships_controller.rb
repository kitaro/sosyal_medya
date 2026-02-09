module Api
  module V1
    class FollowshipsController < ApplicationController
      # POST /api/v1/users/:user_id/follow
      def create
        @user = User.find(params[:user_id])
        result = FollowService.follow(follower: current_user, followed: @user)

        if result.success?
          render json: {
            message: result.followship.pending? ? 'Follow request sent' : 'Following user',
            status: result.followship.status
          }, status: :created
        else
          render json: { error: result.error }, status: :unprocessable_entity
        end
      end

      # DELETE /api/v1/users/:user_id/follow
      def destroy
        @user = User.find(params[:user_id])
        FollowService.unfollow(follower: current_user, followed: @user)

        render json: { message: 'Unfollowed user' }
      end

      # GET /api/v1/follow_requests
      def pending_requests
        @requests = current_user.pending_follow_requests
                                .includes(:follower)
                                .order(created_at: :desc)
                                .page(params[:page])
                                .per(20)

        render json: {
          requests: @requests.map { |req| follow_request_json(req) },
          meta: pagination_meta(@requests)
        }
      end

      # POST /api/v1/follow_requests/:id/accept
      def accept
        @followship = current_user.followships_as_followed.find(params[:id])
        result = FollowService.accept(followship: @followship, current_user: current_user)

        if result.success?
          render json: { message: 'Follow request accepted' }
        else
          render json: { error: result.error }, status: :unprocessable_entity
        end
      end

      # POST /api/v1/follow_requests/:id/reject
      def reject
        @followship = current_user.followships_as_followed.find(params[:id])
        FollowService.reject(followship: @followship)

        render json: { message: 'Follow request rejected' }
      end

      private

      def follow_request_json(followship)
        {
          id: followship.id,
          follower: {
            id: followship.follower.id,
            username: followship.follower.username,
            full_name: followship.follower.profile.full_name,
            avatar_url: followship.follower.profile.avatar_url
          },
          created_at: followship.created_at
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
