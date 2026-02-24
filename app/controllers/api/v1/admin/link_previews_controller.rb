module Api
  module V1
    module Admin
      class LinkPreviewsController < BaseController
        # GET /api/v1/admin/link_previews/stats
        def stats
          total = PostMedium.links.count
          recent_count = PostMedium.links.where('created_at >= ?', 7.days.ago).count

          domain_stats = PostMedium.links
                           .select("regexp_replace(regexp_replace(media_url, '^https?://', ''), '/.*', '') AS domain")
                           .group('domain')

          unique_domains = domain_stats.length

          top = PostMedium.links
                  .select("regexp_replace(regexp_replace(media_url, '^https?://', ''), '/.*', '') AS domain, COUNT(*) AS cnt")
                  .group('domain')
                  .order('cnt DESC')
                  .limit(1)
                  .first

          render json: {
            total: total,
            unique_domains: unique_domains,
            recent_count: recent_count,
            top_domain: top ? { domain: top.domain, posts_count: top.cnt } : nil
          }
        end

        # GET /api/v1/admin/link_previews
        def index
          base = PostMedium.links
                   .select(
                     "regexp_replace(regexp_replace(media_url, '^https?://', ''), '/.*', '') AS domain",
                     'COUNT(*) AS posts_count',
                     'MIN(post_media.created_at) AS first_seen',
                     'MAX(post_media.created_at) AS last_seen',
                     "(array_agg(post_media.media_data->>'title' ORDER BY post_media.created_at DESC))[1] AS sample_title"
                   )
                   .group('domain')

          if params[:search].present?
            base = base.having("regexp_replace(regexp_replace(media_url, '^https?://', ''), '/.*', '') ILIKE ?", "%#{params[:search]}%")
          end

          # Count total before pagination
          count_sql = "SELECT COUNT(*) FROM (#{base.to_sql}) AS subquery"
          total_count = ActiveRecord::Base.connection.select_value(count_sql).to_i

          # Sorting
          ordered = case params[:sort_by]
                    when 'newest' then base.order('last_seen DESC')
                    when 'name' then base.order('domain ASC')
                    else base.order('posts_count DESC, last_seen DESC')
                    end

          page = [params[:page].to_i, 1].max
          per_page = 20
          offset = (page - 1) * per_page
          total_pages = (total_count.to_f / per_page).ceil

          domains = ordered.limit(per_page).offset(offset)

          render json: {
            domains: domains.map { |d|
              {
                domain: d.domain,
                posts_count: d.posts_count,
                first_seen: d.first_seen,
                last_seen: d.last_seen,
                sample_title: d.sample_title
              }
            },
            meta: {
              current_page: page,
              total_pages: total_pages,
              total_count: total_count
            }
          }
        end
      end
    end
  end
end
