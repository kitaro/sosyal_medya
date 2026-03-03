module Api
  module V1
    class LinkReportsController < ApplicationController
      before_action :authenticate_user!

      # POST /api/v1/link_reports
      def create
        url = params[:url].to_s.strip
        return render json: { error: 'url is required' }, status: :bad_request if url.blank?

        report = current_user.link_reports.build(
          url: url,
          reason: params[:reason],
          description: params[:description]&.strip&.first(500)
        )

        if report.save
          LinkReportThresholdChecker.check!(report)
          render json: { message: 'Link report submitted' }, status: :created
        else
          if report.errors[:reporter_id]&.include?('already reported this link')
            render json: { error: 'already_reported' }, status: :unprocessable_entity
          else
            render json: { errors: report.errors.full_messages }, status: :unprocessable_entity
          end
        end
      end

      # GET /api/v1/link_reports/check?url=...
      def check
        url = params[:url].to_s.strip
        return render json: { error: 'url is required' }, status: :bad_request if url.blank?

        reported = current_user.link_reports.exists?(url: url)
        render json: { reported: reported }
      end
    end
  end
end
