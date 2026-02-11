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

        def log_admin_action(action, target)
          target_label = if target.respond_to?(:username)
                           "user #{target.username}"
                         elsif target.respond_to?(:name)
                           "category #{target.name}"
                         else
                           "#{target.class.name.downcase} #{target.id}"
                         end
          Rails.logger.info "[ADMIN] #{current_user.username} performed #{action} on #{target_label}"
        end
      end
    end
  end
end
