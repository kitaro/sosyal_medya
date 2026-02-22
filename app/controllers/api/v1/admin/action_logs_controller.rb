module Api
  module V1
    module Admin
      class ActionLogsController < BaseController
        # GET /api/v1/admin/action_logs
        def index
          @logs = AdminActionLog.includes(:admin_user)
                                .recent
                                .page(params[:page])
                                .per(20)

          # Filters
          @logs = @logs.where(action: params[:action_type]) if params[:action_type].present?
          @logs = @logs.where(admin_user_id: params[:admin_id]) if params[:admin_id].present?

          render json: {
            logs: @logs.map { |log| log_json(log) },
            meta: pagination_meta(@logs)
          }
        end

        private

        def log_json(log)
          {
            id: log.id,
            action: log.action,
            target_type: log.target_type,
            target_id: log.target_id,
            target_label: log.target_label,
            ip_address: log.ip_address,
            created_at: log.created_at,
            admin: {
              id: log.admin_user.id,
              username: log.admin_user.username
            }
          }
        end
      end
    end
  end
end
