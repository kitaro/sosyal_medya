module Api
  module V1
    module Admin
      class ReportsController < BaseController
        # GET /api/v1/admin/reports
        def index
          # This would be implemented when Reports table is added
          render json: {
            message: 'Reports feature coming soon',
            reports: []
          }
        end

        # Placeholder for future implementation:
        # - GET /api/v1/admin/reports/:id
        # - POST /api/v1/admin/reports/:id/resolve
        # - POST /api/v1/admin/reports/:id/dismiss
      end
    end
  end
end
