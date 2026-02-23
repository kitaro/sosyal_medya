module Api
  module V1
    class ReportsController < ApplicationController
      # POST /api/v1/reports
      def create
        reportable = find_reportable
        return render json: { error: 'Invalid reportable type' }, status: :bad_request unless reportable

        report = current_user.submitted_reports.build(
          reportable: reportable,
          reason: params[:reason],
          description: params[:description]&.strip&.first(500)
        )

        if report.save
          render json: { message: 'Report submitted successfully' }, status: :created
        else
          if report.errors[:reporter_id]&.include?('already reported this content')
            render json: { error: 'already_reported' }, status: :unprocessable_entity
          else
            render json: { errors: report.errors.full_messages }, status: :unprocessable_entity
          end
        end
      end

      private

      def find_reportable
        case params[:reportable_type]
        when 'Post'    then Post.find_by(id: params[:reportable_id])
        when 'Comment' then Comment.find_by(id: params[:reportable_id])
        when 'User'    then User.find_by(id: params[:reportable_id])
        when 'Repost'       then Repost.find_by(id: params[:reportable_id])
        when 'Conversation' then Conversation.find_by(id: params[:reportable_id])
        end
      end
    end
  end
end
