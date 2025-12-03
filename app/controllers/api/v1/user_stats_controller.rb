module Api
  module V1
    class UserStatsController < ApplicationController
      # GET /api/v1/stats
      def show
        render json: {
          stats: current_user.stat,
          activity: {
            last_sign_in_at: current_user.stat.last_sign_in_at,
            last_activity_at: current_user.stat.last_activity_at,
            total_sign_ins: current_user.stat.sign_in_count
          }
        }
      end
    end
  end
end
