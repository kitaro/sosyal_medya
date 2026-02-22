module Api
  module V1
    class BlocksController < ApplicationController
      include UserSerializer

      # GET /api/v1/blocks
      def index
        blocked = current_user.blocked_users
                              .includes(:user_profile)
                              .order('blocks.created_at DESC')
                              .page(params[:page]).per(20)

        render json: {
          blocked_users: blocked.map { |u| serialize_user_mini(u) },
          meta: pagination_meta(blocked)
        }
      end

      # POST /api/v1/users/:user_id/block
      def create
        user = User.find_by_username_or_id!(params[:user_id])
        result = BlockService.block(blocker: current_user, blocked: user)

        if result.success?
          render json: { message: 'User blocked' }, status: :created
        else
          render json: { error: result.error }, status: :unprocessable_entity
        end
      end

      # DELETE /api/v1/users/:user_id/block
      def destroy
        user = User.find_by_username_or_id!(params[:user_id])
        result = BlockService.unblock(blocker: current_user, blocked: user)

        if result.success?
          render json: { message: 'User unblocked' }
        else
          render json: { error: result.error }, status: :unprocessable_entity
        end
      end
    end
  end
end
