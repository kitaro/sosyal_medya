module Api
  module V1
    module Admin
      class UsersController < BaseController
        # GET /api/v1/admin/users
        def index
          @users = User.includes(:user_profile, :user_stat)
                      .order(created_at: :desc)
                      .page(params[:page])
                      .per(50)

          # Filters
          @users = @users.where(account_status: params[:status]) if params[:status].present?
          @users = @users.where(email_verified: params[:verified]) if params[:verified].present?
          @users = @users.where('username ILIKE ?', "%#{params[:search]}%") if params[:search].present?

          render json: {
            users: @users.map { |u| admin_user_json(u) },
            meta: pagination_meta(@users)
          }
        end

        # GET /api/v1/admin/users/:id
        def show
          @user = User.includes(:user_profile, :user_stat, :user_preference).find(params[:id])

          render json: {
            user: admin_user_json(@user, detailed: true),
            profile: @user.profile,
            stats: @user.stat,
            preferences: @user.preference,
            login_history: recent_login_logs(@user),
            activity: user_activity(@user)
          }
        end

        # POST /api/v1/admin/users/:id/suspend
        def suspend
          @user = User.find(params[:id])

          if @user.admin?
            render json: { error: 'Cannot suspend admin users' }, status: :forbidden
            return
          end

          @user.update!(account_status: 'suspended')

          # Log admin action
          log_admin_action('suspend_user', @user)

          # Send notification to user
          # UserMailer.account_suspended(@user, params[:reason]).deliver_later

          render json: {
            message: 'User suspended successfully',
            user: admin_user_json(@user)
          }
        end

        # POST /api/v1/admin/users/:id/activate
        def activate
          @user = User.find(params[:id])
          @user.update!(account_status: 'active')

          # Log admin action
          log_admin_action('activate_user', @user)

          # Send notification to user
          # UserMailer.account_activated(@user).deliver_later

          render json: {
            message: 'User activated successfully',
            user: admin_user_json(@user)
          }
        end

        # DELETE /api/v1/admin/users/:id/delete_account
        def delete_account
          @user = User.find(params[:id])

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
          @user = User.find(params[:id])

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

        def admin_user_params
          params.require(:user).permit(:email, :username, :email_verified, :account_status)
        end

        def admin_user_json(user, detailed: false)
          data = {
            id: user.id,
            username: user.username,
            email: user.email,
            account_status: user.account_status,
            email_verified: user.email_verified,
            created_at: user.created_at,
            stats: {
              followers_count: user.stat.followers_count,
              following_count: user.stat.following_count,
              posts_count: user.stat.posts_count,
              sign_in_count: user.stat.sign_in_count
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

        def user_activity(user)
          {
            total_posts: user.posts.count,
            total_comments: user.comments.count,
            total_likes_given: user.likes.count,
            total_likes_received: user.stat.likes_received_count,
            total_reposts: user.reposts.count
          }
        end

        def log_admin_action(action, target)
          Rails.logger.info "[ADMIN] #{current_user.username} performed #{action} on user #{target.username}"
          # Optionally: Store in admin_logs table
        end

        def pagination_meta(collection)
          {
            current_page: collection.current_page,
            total_pages: collection.total_pages,
            total_count: collection.total_count
          }
        end
      end
    end
  end
end
