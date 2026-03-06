# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_03_06_195431) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pg_trgm"

  create_table "active_storage_attachments", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.string "content_type"
    t.datetime "created_at", null: false
    t.string "filename", null: false
    t.string "key", null: false
    t.text "metadata"
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "admin_action_logs", force: :cascade do |t|
    t.string "action", null: false
    t.bigint "admin_user_id", null: false
    t.datetime "created_at", null: false
    t.jsonb "details", default: {}
    t.string "ip_address"
    t.integer "target_id"
    t.string "target_label"
    t.string "target_type"
    t.datetime "updated_at", null: false
    t.index ["action"], name: "index_admin_action_logs_on_action"
    t.index ["admin_user_id"], name: "index_admin_action_logs_on_admin_user_id"
    t.index ["created_at"], name: "index_admin_action_logs_on_created_at"
    t.index ["target_type", "target_id"], name: "index_admin_action_logs_on_target_type_and_target_id"
  end

  create_table "blacklisted_domains", force: :cascade do |t|
    t.bigint "admin_user_id", null: false
    t.datetime "created_at", null: false
    t.string "domain", null: false
    t.string "reason"
    t.datetime "updated_at", null: false
    t.index ["admin_user_id"], name: "index_blacklisted_domains_on_admin_user_id"
    t.index ["domain"], name: "index_blacklisted_domains_on_domain", unique: true
  end

  create_table "blocks", force: :cascade do |t|
    t.bigint "blocked_id", null: false
    t.bigint "blocker_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["blocked_id"], name: "idx_blocks_blocked"
    t.index ["blocker_id", "blocked_id"], name: "idx_blocks_unique", unique: true
  end

  create_table "bookmarks", force: :cascade do |t|
    t.string "collection_name"
    t.datetime "created_at", null: false
    t.text "notes"
    t.bigint "post_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["collection_name"], name: "index_bookmarks_on_collection_name"
    t.index ["created_at"], name: "index_bookmarks_on_created_at"
    t.index ["post_id"], name: "index_bookmarks_on_post_id"
    t.index ["user_id", "created_at"], name: "idx_bookmarks_user_created", order: { created_at: :desc }
    t.index ["user_id", "post_id", "collection_name"], name: "index_bookmarks_on_user_post_collection_not_null", unique: true, where: "(collection_name IS NOT NULL)"
    t.index ["user_id", "post_id"], name: "index_bookmarks_on_user_post_null_collection", unique: true, where: "(collection_name IS NULL)"
    t.index ["user_id"], name: "index_bookmarks_on_user_id"
  end

  create_table "categories", force: :cascade do |t|
    t.string "color"
    t.datetime "created_at", null: false
    t.text "description"
    t.jsonb "description_translations", default: {}
    t.string "icon"
    t.boolean "is_public", default: true
    t.string "name", null: false
    t.jsonb "name_translations", default: {}
    t.integer "posts_count", default: 0, null: false
    t.string "slug", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.index "lower((slug)::text)", name: "index_categories_on_lower_slug", unique: true
    t.index ["name", "user_id"], name: "index_categories_on_name_and_user_id", unique: true, where: "(user_id IS NOT NULL)"
    t.index ["name"], name: "index_categories_on_name", unique: true, where: "(user_id IS NULL)"
    t.index ["name"], name: "index_categories_on_name_trgm", opclass: :gin_trgm_ops, using: :gin
    t.index ["slug"], name: "index_categories_on_slug"
    t.index ["user_id"], name: "index_categories_on_user_id"
  end

  create_table "comments", force: :cascade do |t|
    t.text "content", null: false
    t.datetime "created_at", null: false
    t.bigint "post_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["post_id", "created_at"], name: "idx_comments_post_created", order: { created_at: :desc }
    t.index ["post_id"], name: "index_comments_on_post_id"
    t.index ["user_id", "created_at"], name: "idx_comments_user_created", order: { created_at: :desc }
    t.index ["user_id"], name: "index_comments_on_user_id"
  end

  create_table "content_moderations", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.jsonb "details", default: {}
    t.string "flagged_by"
    t.bigint "post_id", null: false
    t.string "rejection_reason"
    t.string "status", default: "pending", null: false
    t.datetime "updated_at", null: false
    t.index ["post_id", "status"], name: "index_content_moderations_on_post_id_and_status"
    t.index ["post_id"], name: "index_content_moderations_on_post_id"
    t.index ["status"], name: "index_content_moderations_on_status"
  end

  create_table "conversation_participants", force: :cascade do |t|
    t.datetime "accepted_at"
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.datetime "last_read_at"
    t.datetime "left_at"
    t.boolean "muted", default: false, null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["conversation_id", "user_id"], name: "idx_conv_participants_unique", unique: true
    t.index ["conversation_id"], name: "index_conversation_participants_on_conversation_id"
    t.index ["user_id", "accepted_at", "left_at"], name: "idx_conv_part_user_accepted_left"
    t.index ["user_id", "conversation_id"], name: "idx_conv_part_user_conv"
    t.index ["user_id", "left_at"], name: "idx_conv_participants_active"
    t.index ["user_id"], name: "index_conversation_participants_on_user_id"
  end

  create_table "conversations", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "created_by_id", null: false
    t.string "group_name"
    t.boolean "is_group", default: false, null: false
    t.datetime "last_message_at"
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_conversations_on_created_by_id"
    t.index ["is_group"], name: "idx_conversations_is_group"
    t.index ["last_message_at"], name: "index_conversations_on_last_message_at", order: :desc
  end

  create_table "followships", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "followed_id", null: false
    t.bigint "follower_id", null: false
    t.string "status", default: "accepted", null: false
    t.datetime "updated_at", null: false
    t.index ["followed_id", "status"], name: "index_followships_on_followed_id_and_status"
    t.index ["followed_id"], name: "index_followships_on_followed_id"
    t.index ["follower_id", "followed_id"], name: "index_followships_on_follower_id_and_followed_id", unique: true
    t.index ["follower_id", "status"], name: "idx_followships_follower_status"
    t.index ["follower_id"], name: "index_followships_on_follower_id"
    t.index ["status"], name: "index_followships_on_status"
  end

  create_table "hashtags", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.integer "posts_count", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["name"], name: "index_hashtags_on_name", unique: true
    t.index ["name"], name: "index_hashtags_on_name_trgm", opclass: :gin_trgm_ops, using: :gin
  end

  create_table "likes", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "post_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["post_id"], name: "index_likes_on_post_id"
    t.index ["user_id", "post_id"], name: "index_likes_on_user_id_and_post_id", unique: true
    t.index ["user_id"], name: "index_likes_on_user_id"
  end

  create_table "link_clicks", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "post_id", null: false
    t.string "url", null: false
    t.bigint "user_id", null: false
    t.index ["post_id"], name: "index_link_clicks_on_post_id"
    t.index ["url", "created_at"], name: "index_link_clicks_on_url_and_created_at"
    t.index ["user_id", "post_id", "url", "created_at"], name: "index_link_clicks_dedup"
    t.index ["user_id"], name: "index_link_clicks_on_user_id"
  end

  create_table "link_health_checks", force: :cascade do |t|
    t.integer "check_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.string "error_message"
    t.boolean "healthy", default: true, null: false
    t.datetime "last_checked_at", null: false
    t.integer "redirect_count", default: 0, null: false
    t.integer "status_code"
    t.datetime "updated_at", null: false
    t.string "url", null: false
    t.index ["healthy", "last_checked_at"], name: "index_link_health_checks_on_healthy_and_last_checked_at"
    t.index ["url"], name: "index_link_health_checks_on_url", unique: true
  end

  create_table "link_reports", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "description"
    t.string "domain", null: false
    t.string "reason", null: false
    t.bigint "reporter_id", null: false
    t.datetime "resolved_at"
    t.bigint "resolved_by_id"
    t.string "status", default: "pending", null: false
    t.datetime "updated_at", null: false
    t.string "url", null: false
    t.index ["domain"], name: "index_link_reports_on_domain"
    t.index ["reporter_id", "url"], name: "idx_link_reports_unique_user_url", unique: true
    t.index ["reporter_id"], name: "index_link_reports_on_reporter_id"
    t.index ["resolved_by_id"], name: "index_link_reports_on_resolved_by_id"
    t.index ["status"], name: "index_link_reports_on_status"
  end

  create_table "message_images", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "image_url", null: false
    t.bigint "message_id", null: false
    t.integer "position", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["message_id"], name: "index_message_images_on_message_id"
  end

  create_table "message_reactions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "emoji", null: false
    t.bigint "message_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["message_id", "user_id", "emoji"], name: "idx_message_reactions_unique", unique: true
    t.index ["message_id"], name: "index_message_reactions_on_message_id"
    t.index ["user_id"], name: "index_message_reactions_on_user_id"
  end

  create_table "messages", force: :cascade do |t|
    t.text "content"
    t.bigint "conversation_id", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "message_type", default: "text", null: false
    t.bigint "sender_id", null: false
    t.datetime "updated_at", null: false
    t.index ["conversation_id", "created_at"], name: "idx_messages_conv_created", order: { created_at: :desc }
    t.index ["conversation_id", "sender_id", "created_at"], name: "idx_messages_conv_sender_created"
    t.index ["conversation_id"], name: "index_messages_on_conversation_id"
    t.index ["deleted_at"], name: "index_messages_on_deleted_at", where: "(deleted_at IS NOT NULL)"
    t.index ["sender_id"], name: "index_messages_on_sender_id"
  end

  create_table "nexus_entities_entities", force: :cascade do |t|
    t.string "avatar_url"
    t.string "cover_url"
    t.datetime "created_at", null: false
    t.text "description"
    t.datetime "ends_at"
    t.string "entity_type", null: false
    t.integer "followers_count", default: 0, null: false
    t.string "location"
    t.integer "members_count", default: 0, null: false
    t.jsonb "metadata", default: {}, null: false
    t.string "name", null: false
    t.bigint "owner_id", null: false
    t.string "slug", null: false
    t.datetime "starts_at"
    t.datetime "updated_at", null: false
    t.boolean "verified", default: false, null: false
    t.string "visibility", default: "public", null: false
    t.string "website"
    t.index "to_tsvector('simple'::regconfig, (COALESCE(name, ''::character varying))::text)", name: "idx_entities_search_name", using: :gin
    t.index ["entity_type"], name: "index_nexus_entities_entities_on_entity_type"
    t.index ["owner_id"], name: "index_nexus_entities_entities_on_owner_id"
    t.index ["slug"], name: "index_nexus_entities_entities_on_slug", unique: true
    t.index ["visibility"], name: "index_nexus_entities_entities_on_visibility"
  end

  create_table "nexus_entities_entity_connections", force: :cascade do |t|
    t.string "connection_type", null: false
    t.datetime "created_at", null: false
    t.jsonb "metadata", default: {}, null: false
    t.bigint "source_entity_id", null: false
    t.bigint "target_entity_id", null: false
    t.datetime "updated_at", null: false
    t.index ["source_entity_id", "target_entity_id", "connection_type"], name: "idx_entity_connections_unique", unique: true
    t.index ["source_entity_id"], name: "index_nexus_entities_entity_connections_on_source_entity_id"
    t.index ["target_entity_id"], name: "index_nexus_entities_entity_connections_on_target_entity_id"
  end

  create_table "nexus_entities_entity_memberships", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "ended_at"
    t.bigint "entity_id", null: false
    t.jsonb "metadata", default: {}, null: false
    t.string "role"
    t.date "started_at"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.string "visibility", default: "public", null: false
    t.index ["entity_id", "user_id"], name: "idx_entity_memberships_unique", unique: true
    t.index ["entity_id"], name: "index_nexus_entities_entity_memberships_on_entity_id"
    t.index ["user_id"], name: "index_nexus_entities_entity_memberships_on_user_id"
  end

  create_table "notifications", force: :cascade do |t|
    t.bigint "actor_id", null: false
    t.text "content"
    t.datetime "created_at", null: false
    t.bigint "notifiable_id", null: false
    t.string "notifiable_type", null: false
    t.string "notification_type", null: false
    t.datetime "read_at"
    t.bigint "recipient_id", null: false
    t.datetime "updated_at", null: false
    t.index ["actor_id"], name: "index_notifications_on_actor_id"
    t.index ["created_at"], name: "index_notifications_on_created_at"
    t.index ["notifiable_type", "notifiable_id"], name: "index_notifications_on_notifiable_type_and_notifiable_id"
    t.index ["read_at"], name: "index_notifications_on_read_at"
    t.index ["recipient_id", "created_at"], name: "index_notifications_unread", where: "(read_at IS NULL)"
    t.index ["recipient_id", "read_at", "created_at"], name: "idx_notifications_recipient_read_created", order: { created_at: :desc }
    t.index ["recipient_id"], name: "index_notifications_on_recipient_id"
  end

  create_table "post_categories", force: :cascade do |t|
    t.bigint "category_id", null: false
    t.datetime "created_at", null: false
    t.bigint "post_id", null: false
    t.datetime "updated_at", null: false
    t.index ["category_id"], name: "index_post_categories_on_category_id"
    t.index ["post_id", "category_id"], name: "index_post_categories_on_post_id_and_category_id", unique: true
    t.index ["post_id"], name: "index_post_categories_on_post_id"
  end

  create_table "post_events", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "duration_ms"
    t.integer "event_type", null: false
    t.bigint "post_id", null: false
    t.bigint "user_id", null: false
    t.index ["created_at"], name: "index_post_events_on_created_at"
    t.index ["post_id", "event_type"], name: "index_post_events_on_post_id_and_event_type"
    t.index ["post_id"], name: "index_post_events_on_post_id"
    t.index ["user_id", "post_id", "event_type", "created_at"], name: "index_post_events_dedup"
    t.index ["user_id"], name: "index_post_events_on_user_id"
  end

  create_table "post_hashtags", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "hashtag_id", null: false
    t.bigint "post_id", null: false
    t.datetime "updated_at", null: false
    t.index ["hashtag_id", "post_id"], name: "index_post_hashtags_on_hashtag_id_and_post_id"
    t.index ["post_id", "hashtag_id"], name: "index_post_hashtags_on_post_id_and_hashtag_id", unique: true
  end

  create_table "post_images", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "image_url", null: false
    t.integer "position", default: 0
    t.bigint "post_id", null: false
    t.datetime "updated_at", null: false
    t.index ["post_id"], name: "index_post_images_on_post_id"
  end

  create_table "post_media", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.boolean "flagged_suspicious"
    t.json "media_data"
    t.string "media_type", null: false
    t.string "media_url"
    t.integer "position", default: 0
    t.bigint "post_id", null: false
    t.datetime "removed_at"
    t.jsonb "suspicious_reasons"
    t.datetime "updated_at", null: false
    t.index ["media_type"], name: "index_post_media_on_media_type"
    t.index ["media_url"], name: "idx_post_media_media_url"
    t.index ["position"], name: "index_post_media_on_position"
    t.index ["post_id"], name: "index_post_media_on_post_id"
    t.index ["removed_at"], name: "index_post_media_on_removed_at", where: "(removed_at IS NOT NULL)"
  end

  create_table "posts", force: :cascade do |t|
    t.integer "comments_count", default: 0, null: false
    t.text "content"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.boolean "is_edited"
    t.integer "likes_count", default: 0, null: false
    t.datetime "pinned_at"
    t.bigint "primary_category_id", null: false
    t.integer "reposts_count", default: 0, null: false
    t.tsvector "search_vector"
    t.string "short_code", limit: 8, null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.integer "views_count", default: 0, null: false
    t.string "visibility", default: "public", null: false
    t.index "(((likes_count + (comments_count * 2)) + (reposts_count * 3)))", name: "idx_posts_engagement_score", where: "(deleted_at IS NULL)"
    t.index "lower((short_code)::text)", name: "index_posts_on_lower_short_code", unique: true
    t.index ["content"], name: "index_posts_on_content_trgm", opclass: :gin_trgm_ops, using: :gin
    t.index ["created_at"], name: "index_posts_on_created_at"
    t.index ["primary_category_id", "created_at"], name: "idx_posts_category_created_active", order: { created_at: :desc }, where: "(deleted_at IS NULL)"
    t.index ["primary_category_id"], name: "index_posts_on_primary_category_id"
    t.index ["search_vector"], name: "idx_posts_search_vector", using: :gin
    t.index ["short_code"], name: "index_posts_on_short_code", unique: true
    t.index ["user_id", "pinned_at"], name: "index_posts_on_user_pinned", where: "(pinned_at IS NOT NULL)"
    t.index ["user_id", "visibility", "created_at"], name: "idx_posts_user_vis_created", order: { created_at: :desc }
    t.index ["user_id", "visibility", "created_at"], name: "idx_posts_user_vis_created_active", order: { created_at: :desc }, where: "(deleted_at IS NULL)"
    t.index ["user_id"], name: "index_posts_on_user_id"
    t.index ["visibility", "created_at"], name: "idx_posts_visibility_created_active", order: { created_at: :desc }, where: "(deleted_at IS NULL)"
    t.index ["visibility", "created_at"], name: "index_posts_on_visibility_and_created_at", order: { created_at: :desc }
    t.index ["visibility"], name: "index_posts_on_visibility"
  end

  create_table "reports", force: :cascade do |t|
    t.text "admin_note"
    t.datetime "created_at", null: false
    t.text "description"
    t.string "reason", null: false
    t.bigint "reportable_id", null: false
    t.string "reportable_type", null: false
    t.bigint "reporter_id", null: false
    t.datetime "resolved_at"
    t.bigint "resolved_by_id"
    t.string "status", default: "pending", null: false
    t.datetime "updated_at", null: false
    t.index ["reportable_type", "reportable_id"], name: "index_reports_on_reportable"
    t.index ["reporter_id", "reportable_type", "reportable_id"], name: "idx_reports_unique_per_user", unique: true
    t.index ["reporter_id"], name: "index_reports_on_reporter_id"
    t.index ["resolved_by_id"], name: "idx_reports_resolved_by"
    t.index ["status", "created_at"], name: "idx_reports_status_created", order: { created_at: :desc }
    t.index ["status"], name: "index_reports_on_status"
  end

  create_table "reposts", force: :cascade do |t|
    t.text "comment"
    t.datetime "created_at", null: false
    t.bigint "original_post_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["created_at"], name: "index_reposts_on_created_at"
    t.index ["original_post_id"], name: "index_reposts_on_original_post_id"
    t.index ["user_id", "created_at"], name: "idx_reposts_user_created", order: { created_at: :desc }
    t.index ["user_id", "original_post_id"], name: "index_reposts_on_user_id_and_original_post_id", unique: true
    t.index ["user_id"], name: "index_reposts_on_user_id"
  end

  create_table "user_login_logs", force: :cascade do |t|
    t.string "browser"
    t.string "city"
    t.string "country"
    t.datetime "created_at", null: false
    t.string "device_type"
    t.string "failure_reason"
    t.string "ip_address"
    t.datetime "logged_out_at"
    t.boolean "login_successful", default: true
    t.string "os"
    t.integer "session_duration"
    t.datetime "updated_at", null: false
    t.text "user_agent"
    t.bigint "user_id", null: false
    t.index ["created_at"], name: "index_user_login_logs_on_created_at"
    t.index ["ip_address"], name: "index_user_login_logs_on_ip_address"
    t.index ["login_successful"], name: "index_user_login_logs_on_login_successful"
    t.index ["user_id", "created_at"], name: "idx_user_login_logs_user_created", order: { created_at: :desc }
    t.index ["user_id"], name: "index_user_login_logs_on_user_id"
  end

  create_table "user_preferences", force: :cascade do |t|
    t.string "allow_dms_from", default: "everyone", null: false
    t.boolean "allow_tagging", default: true
    t.datetime "created_at", null: false
    t.boolean "email_notifications", default: true
    t.string "locale", default: "en"
    t.json "notification_settings"
    t.json "privacy_settings"
    t.string "profile_visibility", default: "public"
    t.boolean "push_notifications", default: true
    t.boolean "show_online_status", default: true
    t.boolean "show_read_receipts", default: true, null: false
    t.boolean "show_typing_indicator", default: true, null: false
    t.boolean "sms_notifications", default: false
    t.string "theme", default: "light"
    t.string "timezone", default: "UTC"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["user_id"], name: "index_user_preferences_on_user_id", unique: true
  end

  create_table "user_profiles", force: :cascade do |t|
    t.string "avatar_url"
    t.text "bio"
    t.date "birth_date"
    t.string "city"
    t.string "country"
    t.string "cover_photo_url"
    t.datetime "created_at", null: false
    t.string "full_name"
    t.string "gender"
    t.string "motto"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.string "website"
    t.index "to_tsvector('simple'::regconfig, (COALESCE(full_name, ''::character varying))::text)", name: "idx_profiles_search_fullname", using: :gin
    t.index ["country"], name: "index_user_profiles_on_country"
    t.index ["user_id"], name: "index_user_profiles_on_user_id", unique: true
  end

  create_table "user_stats", force: :cascade do |t|
    t.integer "bookmarks_received_count", default: 0, null: false
    t.integer "comments_received_count", default: 0, null: false
    t.datetime "created_at", null: false
    t.integer "followers_count", default: 0, null: false
    t.integer "following_count", default: 0, null: false
    t.datetime "last_activity_at"
    t.datetime "last_sign_in_at"
    t.string "last_sign_in_ip"
    t.integer "likes_received_count", default: 0, null: false
    t.integer "posts_count", default: 0, null: false
    t.integer "reposts_received_count", default: 0, null: false
    t.integer "sign_in_count", default: 0, null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["followers_count"], name: "index_user_stats_on_followers_count"
    t.index ["posts_count"], name: "index_user_stats_on_posts_count"
    t.index ["user_id"], name: "index_user_stats_on_user_id", unique: true
  end

  create_table "user_tokens", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "created_country"
    t.string "created_ip_address"
    t.datetime "expires_at"
    t.json "metadata"
    t.string "token", null: false
    t.string "token_type", null: false
    t.datetime "updated_at", null: false
    t.datetime "used_at"
    t.string "used_country"
    t.string "used_ip_address"
    t.bigint "user_id", null: false
    t.index ["created_ip_address"], name: "index_user_tokens_on_created_ip_address"
    t.index ["expires_at"], name: "index_user_tokens_on_expires_at"
    t.index ["token"], name: "index_user_tokens_on_token", unique: true
    t.index ["token_type"], name: "index_user_tokens_on_token_type"
    t.index ["used_at"], name: "index_user_tokens_on_used_at"
    t.index ["used_ip_address"], name: "index_user_tokens_on_used_ip_address"
    t.index ["user_id", "token_type"], name: "index_user_tokens_active", where: "(used_at IS NULL)"
    t.index ["user_id"], name: "index_user_tokens_on_user_id"
  end

  create_table "user_warnings", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.text "description"
    t.string "reason", null: false
    t.bigint "reportable_id"
    t.string "reportable_type"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.bigint "warned_by_id", null: false
    t.index ["reportable_type", "reportable_id"], name: "index_user_warnings_on_reportable"
    t.index ["user_id", "created_at"], name: "index_user_warnings_on_user_id_and_created_at"
    t.index ["user_id"], name: "index_user_warnings_on_user_id"
    t.index ["warned_by_id"], name: "index_user_warnings_on_warned_by_id"
  end

  create_table "username_histories", force: :cascade do |t|
    t.datetime "changed_at", default: -> { "CURRENT_TIMESTAMP" }, null: false
    t.string "changed_ip_address"
    t.datetime "created_at", null: false
    t.string "new_username", null: false
    t.string "old_username", null: false
    t.datetime "reserved_until", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["old_username", "reserved_until"], name: "index_username_histories_on_reservation"
    t.index ["old_username"], name: "index_username_histories_on_old_username"
    t.index ["user_id", "changed_at"], name: "index_username_histories_on_user_history"
    t.index ["user_id"], name: "index_username_histories_on_user_id"
  end

  create_table "users", force: :cascade do |t|
    t.string "account_status", default: "active", null: false
    t.datetime "created_at", null: false
    t.string "email", null: false
    t.boolean "email_verified", default: false, null: false
    t.boolean "is_admin", default: false, null: false
    t.datetime "last_seen_at"
    t.string "password_digest", null: false
    t.datetime "suspended_until"
    t.datetime "updated_at", null: false
    t.string "username", null: false
    t.integer "warnings_count", default: 0, null: false
    t.index "lower((username)::text)", name: "index_users_on_lower_username", unique: true
    t.index "to_tsvector('simple'::regconfig, (COALESCE(username, ''::character varying))::text)", name: "idx_users_search_username", using: :gin
    t.index ["account_status", "created_at"], name: "idx_users_status_created", order: { created_at: :desc }
    t.index ["account_status"], name: "index_users_on_account_status"
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["email"], name: "index_users_on_email_trgm", opclass: :gin_trgm_ops, using: :gin
    t.index ["is_admin"], name: "index_users_on_is_admin"
    t.index ["username"], name: "index_users_on_username", unique: true
    t.index ["username"], name: "index_users_on_username_trgm", opclass: :gin_trgm_ops, using: :gin
  end

  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "admin_action_logs", "users", column: "admin_user_id"
  add_foreign_key "blacklisted_domains", "users", column: "admin_user_id"
  add_foreign_key "blocks", "users", column: "blocked_id"
  add_foreign_key "blocks", "users", column: "blocker_id"
  add_foreign_key "bookmarks", "posts"
  add_foreign_key "bookmarks", "users"
  add_foreign_key "categories", "users"
  add_foreign_key "comments", "posts"
  add_foreign_key "comments", "users"
  add_foreign_key "content_moderations", "posts"
  add_foreign_key "conversation_participants", "conversations"
  add_foreign_key "conversation_participants", "users"
  add_foreign_key "conversations", "users", column: "created_by_id"
  add_foreign_key "followships", "users", column: "followed_id"
  add_foreign_key "followships", "users", column: "follower_id"
  add_foreign_key "likes", "posts"
  add_foreign_key "likes", "users"
  add_foreign_key "link_reports", "users", column: "reporter_id"
  add_foreign_key "link_reports", "users", column: "resolved_by_id"
  add_foreign_key "message_images", "messages"
  add_foreign_key "message_reactions", "messages"
  add_foreign_key "message_reactions", "users"
  add_foreign_key "messages", "conversations"
  add_foreign_key "messages", "users", column: "sender_id"
  add_foreign_key "nexus_entities_entities", "users", column: "owner_id"
  add_foreign_key "nexus_entities_entity_connections", "nexus_entities_entities", column: "source_entity_id"
  add_foreign_key "nexus_entities_entity_connections", "nexus_entities_entities", column: "target_entity_id"
  add_foreign_key "nexus_entities_entity_memberships", "nexus_entities_entities", column: "entity_id"
  add_foreign_key "nexus_entities_entity_memberships", "users"
  add_foreign_key "notifications", "users", column: "actor_id"
  add_foreign_key "notifications", "users", column: "recipient_id"
  add_foreign_key "post_categories", "categories"
  add_foreign_key "post_categories", "posts"
  add_foreign_key "post_hashtags", "hashtags"
  add_foreign_key "post_hashtags", "posts"
  add_foreign_key "post_images", "posts"
  add_foreign_key "post_media", "posts"
  add_foreign_key "posts", "categories", column: "primary_category_id"
  add_foreign_key "posts", "users"
  add_foreign_key "reports", "users", column: "reporter_id"
  add_foreign_key "reports", "users", column: "resolved_by_id"
  add_foreign_key "reposts", "posts", column: "original_post_id"
  add_foreign_key "reposts", "users"
  add_foreign_key "user_login_logs", "users"
  add_foreign_key "user_preferences", "users"
  add_foreign_key "user_profiles", "users"
  add_foreign_key "user_stats", "users"
  add_foreign_key "user_tokens", "users"
  add_foreign_key "user_warnings", "users"
  add_foreign_key "user_warnings", "users", column: "warned_by_id"
  add_foreign_key "username_histories", "users"
end
