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

        def safe_parse_date(date_string)
          Date.parse(date_string)
        rescue ArgumentError
          nil
        end

        def safe_parse_datetime(datetime_string)
          Time.zone.parse(datetime_string)
        rescue ArgumentError, TypeError
          nil
        end

        def log_admin_action(action, target)
          target_label = if target.respond_to?(:username)
                           "user #{target.username}"
                         elsif target.respond_to?(:name)
                           "#{target.class.name.downcase} #{target.name}"
                         else
                           "#{target.class.name.downcase} #{target.id}"
                         end

          AdminActionLog.create(
            admin_user: current_user,
            action: action,
            target_type: target.class.name,
            target_id: target.id,
            target_label: target_label,
            ip_address: request.remote_ip
          )

          Rails.logger.info "[ADMIN] #{current_user.username} performed #{action} on #{target_label}"
        end
      end
    end
  end
end
