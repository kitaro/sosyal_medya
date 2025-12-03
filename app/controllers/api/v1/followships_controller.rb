module Api
  module V1
    class FollowshipsController < ApplicationController
      # POST /api/v1/users/:user_id/follow
      def create
        @user = User.find(params[:user_id])

        if current_user == @user
          render json: { error: 'Cannot follow yourself' }, status: :unprocessable_entity
          return
        end

        @followship = current_user.followships_as_follower.build(
          followed: @user,
          status: @user.private_account? ? 'pending' : 'accepted'
        )

        if @followship.save
          # Create notification
          notification_type = @followship.pending? ? 'follow_request' : 'follow'
          Notification.create!(
            recipient: @user,
            actor: current_user,
            notifiable: @followship,
            notification_type: notification_type,
            content: @followship.pending? ? 
                     "#{current_user.username} wants to follow you" : 
                     "#{current_user.username} started following you"
          )

          render json: {
            message: @followship.pending? ? 'Follow request sent' : 'Following user',
            status: @followship.status
          }, status: :created
        else
          render json: { errors: @followship.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # DELETE /api/v1/users/:user_id/follow
      def destroy
        @user = User.find(params[:user_id])
        @followship = current_user.followships_as_follower.find_by!(followed: @user)

        @followship.destroy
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

        if @followship.accept!
          # Create notification
          Notification.create!(
            recipient: @followship.follower,
            actor: current_user,
            notifiable: @followship,
            notification_type: 'follow_accepted',
            content: "#{current_user.username} accepted your follow request"
          )

          render json: { message: 'Follow request accepted' }
        else
          render json: { errors: @followship.errors.full_messages }, status: :unprocessable_entity
        end
      end

      # POST /api/v1/follow_requests/:id/reject
      def reject
        @followship = current_user.followships_as_followed.find(params[:id])

        @followship.reject!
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
