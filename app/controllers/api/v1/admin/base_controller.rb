module Api
  module V1
    module Admin
      class BaseController < ApplicationController
        before_action :authenticate_admin!

        private

        def authenticate_admin!
          unless current_user&.admin?
            render json: { error: 'Admin access required' }, status: :forbidden
          end
        end
      end
    end
  end
end
