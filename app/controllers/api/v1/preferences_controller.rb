module Api
  module V1
    class PreferencesController < ApplicationController
      # GET /api/v1/preferences
      def show
        render json: { preferences: current_user.preference }
      end

      # PATCH /api/v1/preferences
      def update
        old_dms_from = current_user.preference.allow_dms_from

        if current_user.preference.update(preference_params)
          # allow_dms_from değiştiyse, 1-1 konuşma partnerlerine arka planda bildir
          if preference_params[:allow_dms_from].present? && old_dms_from != current_user.preference.allow_dms_from
            BroadcastDmPermissionJob.perform_later(current_user.id)
          end

          render json: {
            message: I18n.t('account.preferences_updated'),
            preferences: current_user.preference
          }
        else
          render json: { errors: current_user.preference.errors.full_messages }, status: :unprocessable_entity
        end
      end

      private

      def preference_params
        params.require(:preferences).permit(
          :timezone, :locale, :theme,
          :email_notifications, :push_notifications, :sms_notifications,
          :show_online_status, :allow_tagging, :allow_dms_from,
          :show_read_receipts, :show_typing_indicator, :profile_visibility,
          :notification_settings, :privacy_settings
        )
      end

    end
  end
end
