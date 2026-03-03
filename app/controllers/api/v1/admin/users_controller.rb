module Api
  module V1
    module Admin
      class UsersController < BaseController
        before_action :set_admin_user, only: [
          :show, :posts, :comments, :categories, :reports, :warnings, :blocks,
          :suspend, :activate, :restore, :delete_account, :update
        ]

        # GET /api/v1/admin/users
        def index
          @users = User.includes(:user_profile, :user_stat)

          # Filters
          if params[:status].present? && %w[active suspended deleted].include?(params[:status])
            @users = @users.where(account_status: params[:status])
          end
          if params[:verified].present? && %w[true false].include?(params[:verified])
            @users = @users.where(email_verified: params[:verified])
          end
          if params[:search].present?
            escaped = ActiveRecord::Base.sanitize_sql_like(params[:search])
            @users = @users.where('username ILIKE ? OR email ILIKE ?', "%#{escaped}%", "%#{escaped}%")
          end
          if params[:date_from].present? && (date = safe_parse_date(params[:date_from]))
            @users = @users.where('users.created_at >= ?', date.beginning_of_day)
          end
          if params[:date_to].present? && (date = safe_parse_date(params[:date_to]))
            @users = @users.where('users.created_at <= ?', date.end_of_day)
          end

          # Sorting
          @users = case params[:sort_by]
                   when 'oldest'          then @users.order(created_at: :asc)
                   when 'most_posts'      then @users.joins(:user_stat).order('user_stats.posts_count DESC, users.created_at DESC')
                   when 'most_followers'  then @users.joins(:user_stat).order('user_stats.followers_count DESC, users.created_at DESC')
                   when 'most_engagement' then @users.joins(:user_stat).order(Arel.sql('(user_stats.likes_received_count + user_stats.comments_received_count * 2 + user_stats.reposts_received_count * 3) DESC, users.created_at DESC'))
                   else @users.order(created_at: :desc) # newest (default)
                   end

          @users = @users.page(params[:page]).per(20)

          render json: {
            users: @users.map { |u| admin_user_json(u) },
            meta: pagination_meta(@users)
          }
        end

        # GET /api/v1/admin/users/stats
        def stats
          user_counts = ActiveRecord::Base.connection.select_one(<<~SQL).symbolize_keys
            SELECT
              COUNT(*) AS total,
              COUNT(*) FILTER (WHERE account_status = 'active') AS active,
              COUNT(*) FILTER (WHERE account_status = 'suspended') AS suspended,
              COUNT(*) FILTER (WHERE account_status = 'deleted') AS deleted,
              COUNT(*) FILTER (WHERE email_verified = true) AS verified,
              COUNT(*) FILTER (WHERE email_verified = false) AS unverified
            FROM users
          SQL

          growth = ActiveRecord::Base.connection.select_one(
            ActiveRecord::Base.sanitize_sql_array([<<~SQL, Time.current - 7.days, Time.current - 30.days])
              SELECT
                COUNT(*) FILTER (WHERE created_at > ?) AS last_7_days,
                COUNT(*) FILTER (WHERE created_at > ?) AS last_30_days
              FROM users
            SQL
          )

          render json: {
            users: user_counts,
            growth: {
              last_7_days: growth['last_7_days'].to_i,
              last_30_days: growth['last_30_days'].to_i
            }
          }
        end

        # GET /api/v1/admin/users/:id
        def show

          reports_count = Report.where(reportable: @user).count
          pending_reports = Report.where(reportable: @user, status: 'pending').count

          render json: {
            user: admin_user_json(@user, detailed: true),
            profile: @user.profile,
            stats: @user.stat,
            preferences: @user.preference,
            login_history: recent_login_logs(@user),
            activity: user_activity(@user),
            reports: { total: reports_count, pending: pending_reports },
            warnings: { total: @user.warnings_count },
            blocks: { blocked: @user.blocks_as_blocker.count, blocked_by: @user.blocks_as_blocked.count }
          }
        end

        # GET /api/v1/admin/users/:id/posts
        def posts
          @posts = @user.posts
                       .with_deleted
                       .includes(:primary_category, :categories)

          if params[:visibility].present? && %w[public followers private].include?(params[:visibility])
            @posts = @posts.where(visibility: params[:visibility])
          end
          if params[:search].present?
            escaped = ActiveRecord::Base.sanitize_sql_like(params[:search])
            @posts = @posts.where('content ILIKE ?', "%#{escaped}%")
          end
          if params[:category_id].present?
            cat_id = params[:category_id]
            @posts = @posts.where(
              "posts.primary_category_id = ? OR posts.id IN (SELECT post_id FROM post_categories WHERE category_id = ?)",
              cat_id, cat_id
            )
          end
          if params[:date_from].present? && (date = safe_parse_date(params[:date_from]))
            @posts = @posts.where('posts.created_at >= ?', date.beginning_of_day)
          end
          if params[:date_to].present? && (date = safe_parse_date(params[:date_to]))
            @posts = @posts.where('posts.created_at <= ?', date.end_of_day)
          end

          @posts = case params[:sort_by]
                   when 'oldest'         then @posts.order(created_at: :asc)
                   when 'most_liked'     then @posts.order(likes_count: :desc, created_at: :desc)
                   when 'most_commented' then @posts.order(comments_count: :desc, created_at: :desc)
                   when 'most_viewed'    then @posts.order(views_count: :desc, created_at: :desc)
                   when 'most_engagement' then @posts.order(Arel.sql('(likes_count + comments_count * 2 + reposts_count * 3) DESC, created_at DESC'))
                   else @posts.order(Arel.sql('pinned_at IS NULL, pinned_at DESC, created_at DESC'))
                   end

          @posts = @posts.page(params[:page]).per(20)

          render json: {
            posts: @posts.map { |post|
              {
                id: post.id,
                short_code: post.short_code,
                username: @user.username,
                content: post.content&.truncate(120),
                visibility: post.visibility,
                likes_count: post.likes_count,
                comments_count: post.comments_count,
                reposts_count: post.reposts_count,
                views_count: post.views_count,
                is_deleted: post.deleted?,
                pinned_at: post.pinned_at,
                created_at: post.created_at,
                category: post.primary_category ? { id: post.primary_category.id, name: post.primary_category.translated_name, system: post.primary_category.system_category? } : nil,
                additional_categories: post.categories.map { |c| { id: c.id, name: c.translated_name, system: c.system_category? } }
              }
            },
            meta: pagination_meta(@posts),
            available_categories: begin
              user_post_ids = @user.posts.with_deleted.select(:id)
              primary_ids = Post.with_deleted.where(id: user_post_ids).select(:primary_category_id)
              additional_ids = PostCategory.where(post_id: user_post_ids).select(:category_id)
              Category.where("id IN (#{primary_ids.to_sql}) OR id IN (#{additional_ids.to_sql})")
                      .order(:name)
                      .map { |c| { id: c.id, name: c.translated_name, system: c.user_id.nil? } }
            end
          }
        end

        # GET /api/v1/admin/users/:id/comments
        def comments
          @comments = @user.comments
                          .includes(post: :user)
                          .order(created_at: :desc)
                          .page(params[:page])
                          .per(20)

          report_counts = Report.where(reportable_type: 'Comment', reportable_id: @comments.map(&:id))
                                .group(:reportable_id).count

          render json: {
            comments: @comments.map { |comment|
              {
                id: comment.id,
                body: comment.content&.truncate(120),
                post_id: comment.post_id,
                post_content: comment.post&.content&.truncate(80),
                post_short_code: comment.post&.short_code,
                post_username: comment.post&.user&.username,
                reports_count: report_counts[comment.id] || 0,
                created_at: comment.created_at
              }
            },
            meta: pagination_meta(@comments)
          }
        end

        # GET /api/v1/admin/users/:id/categories
        def categories
          @categories = @user.categories
                            .order(created_at: :desc)
                            .page(params[:page])
                            .per(20)

          render json: {
            categories: @categories.map { |cat|
              {
                id: cat.id,
                name: cat.name,
                slug: cat.slug,
                color: cat.color,
                posts_count: cat.posts_count,
                is_public: cat.is_public,
                created_at: cat.created_at
              }
            },
            meta: pagination_meta(@categories)
          }
        end

        # GET /api/v1/admin/users/:id/reports
        def reports
          @reports = Report.where(reportable: @user)
                          .includes(:reporter, :resolved_by)
                          .order(created_at: :desc)
                          .page(params[:page]).per(20)

          render json: {
            reports: @reports.map { |r| admin_report_json(r) },
            meta: pagination_meta(@reports)
          }
        end

        # GET /api/v1/admin/users/:id/blocks
        def blocks
          blocked_users = @user.blocks_as_blocker
                              .includes(blocked: :user_profile)
                              .order(created_at: :desc)
                              .page(params[:page]).per(20)

          blocked_by_users = @user.blocks_as_blocked
                                 .includes(blocker: :user_profile)
                                 .order(created_at: :desc)
                                 .page(params[:blocked_by_page]).per(20)

          render json: {
            blocked: blocked_users.map { |b|
              { id: b.id, user: admin_block_user_json(b.blocked), created_at: b.created_at }
            },
            blocked_by: blocked_by_users.map { |b|
              { id: b.id, user: admin_block_user_json(b.blocker), created_at: b.created_at }
            },
            meta: {
              blocked: pagination_meta(blocked_users),
              blocked_by: pagination_meta(blocked_by_users)
            }
          }
        end

        # GET /api/v1/admin/users/:id/warnings
        def warnings
          @warnings = @user.warnings
                          .includes(:warned_by)
                          .order(created_at: :desc)
                          .page(params[:page]).per(20)

          render json: {
            warnings: @warnings.map { |w| admin_warning_json(w) },
            meta: pagination_meta(@warnings)
          }
        end

        # POST /api/v1/admin/users/:id/suspend
        def suspend

          if @user.admin?
            render json: { error: 'Cannot suspend admin users' }, status: :forbidden
            return
          end

          suspended_until = params[:duration_days].present? ? Time.current + params[:duration_days].to_i.days : nil
          @user.update!(account_status: 'suspended', suspended_until: suspended_until)

          # Log admin action
          log_admin_action('suspend_user', @user)

          render json: {
            message: 'User suspended successfully',
            user: admin_user_json(@user)
          }
        end

        # POST /api/v1/admin/users/:id/activate
        def activate
          @user.update!(account_status: 'active', suspended_until: nil)

          # Log admin action
          log_admin_action('activate_user', @user)

          render json: {
            message: 'User activated successfully',
            user: admin_user_json(@user)
          }
        end

        # POST /api/v1/admin/users/:id/restore
        def restore

          unless @user.account_status == 'deleted'
            render json: { error: 'User is not deleted' }, status: :unprocessable_entity
            return
          end

          @user.update!(account_status: 'active')

          log_admin_action('restore_user', @user)

          render json: {
            message: 'User restored successfully',
            user: admin_user_json(@user)
          }
        end

        # DELETE /api/v1/admin/users/:id/delete_account
        def delete_account

          if @user.admin?
            render json: { error: 'Cannot delete admin users' }, status: :forbidden
            return
          end

          # Soft delete - mark as deleted but keep data for audit
          @user.update!(account_status: 'deleted')

          # Log admin action
          log_admin_action('delete_user', @user)

          # Optionally: schedule hard delete after 30 days
          # UserDeletionJob.set(wait: 30.days).perform_later(@user.id)

          render json: { message: 'User account deleted successfully' }
        end

        # PATCH /api/v1/admin/users/:id
        def update
          if @user.is_admin? && @user.id != current_user.id
            return render json: { error: 'Cannot modify other admin accounts' }, status: :forbidden
          end

          if @user.update(admin_user_params)
            log_admin_action('update_user', @user)

            render json: {
              message: 'User updated successfully',
              user: admin_user_json(@user)
            }
          else
            render json: { errors: @user.errors.full_messages }, status: :unprocessable_entity
          end
        end

        private

        def set_admin_user
          @user = User.includes(:user_profile, :user_stat, :user_preference).find(params[:id])
        end

        def admin_user_params
          params.require(:user).permit(:email, :username, :email_verified, :account_status)
        end

        def admin_user_json(user, detailed: false)
          data = {
            id: user.id,
            username: user.username,
            email: user.email,
            account_status: user.account_status,
            suspended_until: user.suspended_until,
            email_verified: user.email_verified,
            created_at: user.created_at,
            stats: {
              followers_count: user.stat.followers_count,
              following_count: user.stat.following_count,
              posts_count: user.stat.posts_count,
              sign_in_count: user.stat.sign_in_count,
              likes_received_count: user.stat.likes_received_count,
              comments_received_count: user.stat.comments_received_count,
              reposts_received_count: user.stat.reposts_received_count
            }
          }

          if detailed
            data[:full_name] = user.profile.full_name
            data[:bio] = user.profile.bio
            data[:country] = user.profile.country
            data[:last_sign_in_at] = user.stat.last_sign_in_at
            data[:last_sign_in_ip] = user.stat.last_sign_in_ip
            data[:last_activity_at] = user.stat.last_activity_at
          end

          data
        end

        def recent_login_logs(user)
          user.user_login_logs
              .order(created_at: :desc)
              .limit(10)
              .map do |log|
                {
                  ip_address: log.ip_address,
                  device_type: log.device_type,
                  browser: log.browser,
                  os: log.os,
                  country: log.country,
                  city: log.city,
                  login_successful: log.login_successful,
                  created_at: log.created_at
                }
              end
        end

        def admin_report_json(report)
          {
            id: report.id,
            reason: report.reason,
            status: report.status,
            reporter: { id: report.reporter.id, username: report.reporter.username },
            admin_note: report.admin_note,
            resolved_at: report.resolved_at,
            resolved_by: report.resolved_by ? { id: report.resolved_by.id, username: report.resolved_by.username } : nil,
            created_at: report.created_at
          }
        end

        def admin_warning_json(warning)
          {
            id: warning.id,
            reason: warning.reason,
            description: warning.description,
            reportable_type: warning.reportable_type,
            reportable_id: warning.reportable_id,
            warned_by: { id: warning.warned_by.id, username: warning.warned_by.username },
            created_at: warning.created_at
          }
        end

        def admin_block_user_json(user)
          {
            id: user.id,
            username: user.username,
            email: user.email,
            account_status: user.account_status,
            full_name: user.profile&.full_name
          }
        end

        def user_activity(user)
          stat = user.stat
          counts = ActiveRecord::Base.connection.select_one(
            ActiveRecord::Base.sanitize_sql_array([
              "SELECT (SELECT COUNT(*) FROM comments WHERE user_id = ?) AS total_comments,
                      (SELECT COUNT(*) FROM likes WHERE user_id = ?) AS total_likes_given,
                      (SELECT COUNT(*) FROM categories WHERE user_id = ?) AS total_categories",
              user.id, user.id, user.id
            ])
          )
          total_engagement = stat.likes_received_count + counts['total_comments'].to_i + stat.reposts_received_count
          followers = [stat.followers_count, 1].max
          engagement_rate = (total_engagement.to_f / followers * 100).round(2)

          {
            total_posts: stat.posts_count,
            total_comments: counts['total_comments'].to_i,
            total_likes_given: counts['total_likes_given'].to_i,
            total_likes_received: stat.likes_received_count,
            total_reposts: stat.reposts_received_count,
            total_categories: counts['total_categories'].to_i,
            total_engagement: total_engagement,
            engagement_rate: engagement_rate
          }
        end

      end
    end
  end
end
