class PerformanceIndexes < ActiveRecord::Migration[8.1]
  disable_ddl_transaction!

  def change
    # ============================================================
    # HIGH PRIORITY: Unique indexes for one-to-one relationships
    # ============================================================

    # user_preferences: enforce one preference per user
    remove_index :user_preferences, :user_id, name: "index_user_preferences_on_user_id"
    add_index :user_preferences, :user_id, unique: true, algorithm: :concurrently, name: "index_user_preferences_on_user_id"

    # user_profiles: enforce one profile per user
    remove_index :user_profiles, :user_id, name: "index_user_profiles_on_user_id"
    add_index :user_profiles, :user_id, unique: true, algorithm: :concurrently, name: "index_user_profiles_on_user_id"

    # user_stats: enforce one stat per user
    remove_index :user_stats, :user_id, name: "index_user_stats_on_user_id"
    add_index :user_stats, :user_id, unique: true, algorithm: :concurrently, name: "index_user_stats_on_user_id"

    # ============================================================
    # HIGH PRIORITY: Engagement score expression index for trending/discover
    # ============================================================
    add_index :posts,
              "(likes_count + comments_count * 2 + reposts_count * 3)",
              name: "idx_posts_engagement_score",
              order: :desc,
              where: "deleted_at IS NULL",
              using: :btree,
              algorithm: :concurrently

    # ============================================================
    # MEDIUM PRIORITY: Missing composite indexes
    # ============================================================

    # post_media: link preview system queries by post + type + removed status
    add_index :post_media, :media_url, algorithm: :concurrently, name: "idx_post_media_media_url"

    # reports: admin moderation workflow — filter by status, sort by date
    add_index :reports, [:status, :created_at],
              order: { created_at: :desc },
              algorithm: :concurrently,
              name: "idx_reports_status_created"

    # posts: category-based listing and trending categories
    add_index :posts, [:primary_category_id, :created_at],
              order: { created_at: :desc },
              where: "deleted_at IS NULL",
              algorithm: :concurrently,
              name: "idx_posts_category_created_active"

    # users: admin user listing — filter by status, sort by date
    add_index :users, [:account_status, :created_at],
              order: { created_at: :desc },
              algorithm: :concurrently,
              name: "idx_users_status_created"

    # comments: admin user detail — user's comments sorted by date
    add_index :comments, [:user_id, :created_at],
              order: { created_at: :desc },
              algorithm: :concurrently,
              name: "idx_comments_user_created"

    # user_login_logs: admin login history — user's logins sorted by date
    add_index :user_login_logs, [:user_id, :created_at],
              order: { created_at: :desc },
              algorithm: :concurrently,
              name: "idx_user_login_logs_user_created"

    # ============================================================
    # CLEANUP: Remove duplicate indexes (write overhead without benefit)
    # ============================================================

    # reports: identical polymorphic indexes
    remove_index :reports, name: "index_reports_on_reportable_type_and_reportable_id"

    # reports: identical resolved_by indexes
    remove_index :reports, name: "index_reports_on_resolved_by_id"

    # post_hashtags: single-column indexes covered by composites
    remove_index :post_hashtags, name: "index_post_hashtags_on_hashtag_id"
    remove_index :post_hashtags, name: "index_post_hashtags_on_post_id"
  end
end
