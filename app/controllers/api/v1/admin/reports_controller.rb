module Api
  module V1
    module Admin
      class ReportsController < BaseController
        # GET /api/v1/admin/reports
        # Returns reports grouped by reportable (content-based grouping)
        def index
          base = Report.all
          base = base.where(status: params[:status]) if params[:status].present? && Report::STATUSES.include?(params[:status])
          base = base.where(reason: params[:reason]) if params[:reason].present? && Report::REASONS.include?(params[:reason])
          base = base.where(reportable_type: params[:type]) if params[:type].present? && %w[Post Comment User Repost Conversation].include?(params[:type])

          grouped = base.group(:reportable_type, :reportable_id)
                        .select(
                          'reportable_type, reportable_id',
                          'COUNT(*) as reports_count',
                          "COUNT(*) FILTER (WHERE status = 'pending') as pending_count",
                          'MIN(created_at) as first_reported_at',
                          'MAX(created_at) as last_reported_at',
                          "json_agg(DISTINCT reason) as reasons_json"
                        )
                        .order(Arel.sql("COUNT(*) FILTER (WHERE status = 'pending') DESC, MAX(created_at) DESC"))

          # Manual pagination (Kaminari doesn't support grouped queries)
          page = (params[:page] || 1).to_i
          per_page = 20
          total_count = base.select(:reportable_type, :reportable_id).distinct.count
          items = grouped.offset((page - 1) * per_page).limit(per_page).to_a

          reportables = load_reportables(items)

          render json: {
            reports: items.map { |item| grouped_report_json(item, reportables) },
            meta: raw_pagination_meta(page, per_page, total_count)
          }
        end

        # GET /api/v1/admin/reports/:reportable_type/:reportable_id
        def show
          validate_reportable_type!

          reports = Report.includes(:reporter, :resolved_by)
                          .where(reportable_type: params[:reportable_type], reportable_id: params[:reportable_id])
                          .recent

          return render json: { error: 'No reports found' }, status: :not_found if reports.empty?

          reportable = find_reportable(params[:reportable_type], params[:reportable_id])

          render json: {
            reportable_type: params[:reportable_type],
            reportable_id: params[:reportable_id].to_i,
            reportable_summary: reportable_summary(reportable, params[:reportable_type]),
            reports_count: reports.size,
            pending_count: reports.count { |r| r.status == 'pending' },
            reports: reports.map { |r| individual_report_json(r) }
          }
        end

        # POST /api/v1/admin/reports/:reportable_type/:reportable_id/resolve
        def resolve
          validate_reportable_type!

          reports = Report.pending.where(
            reportable_type: params[:reportable_type],
            reportable_id: params[:reportable_id]
          )

          count = reports.count
          return render json: { error: 'No pending reports' }, status: :unprocessable_entity if count.zero?

          now = Time.current
          reports.update_all(
            status: 'resolved',
            resolved_by_id: current_user.id,
            resolved_at: now,
            admin_note: params[:admin_note],
            updated_at: now
          )

          log_admin_action('resolve_report', reports.first || build_log_target)

          # Issue warning if requested (default: true)
          warning_issued = false
          if params[:warn_user] != false
            reportable = find_reportable(params[:reportable_type], params[:reportable_id])
            content_owner = find_content_owner(reportable)

            if content_owner && content_owner != current_user
              primary_reason = reports.reorder('').group(:reason).order(Arel.sql('COUNT(*) DESC')).limit(1).pluck(:reason).first || 'other'

              UserWarning.create!(
                user: content_owner,
                warned_by: current_user,
                reason: primary_reason,
                description: params[:admin_note],
                reportable_type: params[:reportable_type],
                reportable_id: params[:reportable_id]
              )

              log_admin_action('warn_user', content_owner)
              warning_issued = true
            end
          end

          render json: { message: "#{count} reports resolved", resolved_count: count, warning_issued: warning_issued }
        end

        # POST /api/v1/admin/reports/:reportable_type/:reportable_id/dismiss
        def dismiss
          validate_reportable_type!

          reports = Report.pending.where(
            reportable_type: params[:reportable_type],
            reportable_id: params[:reportable_id]
          )

          count = reports.count
          return render json: { error: 'No pending reports' }, status: :unprocessable_entity if count.zero?

          now = Time.current
          reports.update_all(
            status: 'dismissed',
            resolved_by_id: current_user.id,
            resolved_at: now,
            admin_note: params[:admin_note],
            updated_at: now
          )

          log_admin_action('dismiss_report', reports.first || build_log_target)

          render json: { message: "#{count} reports dismissed", dismissed_count: count }
        end

        private

        def validate_reportable_type!
          unless %w[Post Comment User Repost Conversation].include?(params[:reportable_type])
            render json: { error: 'Invalid reportable type' }, status: :bad_request
          end
        end

        def find_reportable(type, id)
          case type
          when 'Post'    then Post.find_by(id: id)
          when 'Comment' then Comment.find_by(id: id)
          when 'User'    then User.find_by(id: id)
          when 'Repost'       then Repost.find_by(id: id)
          when 'Conversation' then Conversation.find_by(id: id)
          end
        end

        def load_reportables(items)
          grouped_by_type = items.group_by(&:reportable_type)
          result = {}

          grouped_by_type.each do |type, group_items|
            ids = group_items.map(&:reportable_id)
            records = case type
                      when 'Post'    then Post.includes(:user).where(id: ids).index_by(&:id)
                      when 'Comment' then Comment.includes(:user).where(id: ids).index_by(&:id)
                      when 'User'    then User.where(id: ids).index_by(&:id)
                      when 'Repost'       then Repost.includes(:user, :original_post).where(id: ids).index_by(&:id)
                      when 'Conversation' then Conversation.includes(:created_by, conversation_participants: :user).where(id: ids).index_by(&:id)
                      else {}
                      end

            records.each { |id, record| result["#{type}_#{id}"] = record }
          end

          result
        end

        def grouped_report_json(item, reportables)
          reportable = reportables["#{item.reportable_type}_#{item.reportable_id}"]
          reasons = begin
            JSON.parse(item.reasons_json)
          rescue
            []
          end

          {
            reportable_type: item.reportable_type,
            reportable_id: item.reportable_id,
            reports_count: item.reports_count.to_i,
            pending_count: item.pending_count.to_i,
            reasons: reasons,
            first_reported_at: item.first_reported_at,
            last_reported_at: item.last_reported_at,
            reportable_summary: reportable_summary(reportable, item.reportable_type)
          }
        end

        def individual_report_json(report)
          {
            id: report.id,
            reason: report.reason,
            description: report.description,
            status: report.status,
            reporter: {
              id: report.reporter.id,
              username: report.reporter.username
            },
            admin_note: report.admin_note,
            resolved_at: report.resolved_at,
            resolved_by: report.resolved_by ? { id: report.resolved_by.id, username: report.resolved_by.username } : nil,
            created_at: report.created_at
          }
        end

        def reportable_summary(reportable, type)
          return { deleted: true } unless reportable

          case type
          when 'Post'
            {
              content: reportable.content&.truncate(200),
              username: reportable.user.username,
              user_id: reportable.user.id
            }
          when 'Comment'
            {
              content: reportable.content&.truncate(200),
              username: reportable.user.username,
              user_id: reportable.user.id,
              post_id: reportable.post_id
            }
          when 'User'
            {
              username: reportable.username,
              email: reportable.email,
              user_id: reportable.id
            }
          when 'Repost'
            {
              content: reportable.comment&.truncate(200),
              username: reportable.user.username,
              user_id: reportable.user.id,
              post_id: reportable.original_post_id
            }
          when 'Conversation'
            {
              group_name: reportable.group_name,
              participant_count: reportable.conversation_participants.select { |cp| cp.left_at.nil? }.size,
              created_by: reportable.created_by.username,
              user_id: reportable.created_by_id
            }
          end
        end

        def find_content_owner(reportable)
          return nil unless reportable

          case reportable
          when User then reportable
          when Conversation then reportable.created_by
          else reportable.respond_to?(:user) ? reportable.user : nil
          end
        end

        def build_log_target
          Report.new(reportable_type: params[:reportable_type], reportable_id: params[:reportable_id])
        end
      end
    end
  end
end
