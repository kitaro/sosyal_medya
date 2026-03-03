module Api
  module V1
    module Admin
      class LinkPreviewsController < BaseController
        DOMAIN_EXPR = "regexp_replace(regexp_replace(regexp_replace(media_url, '^https?://', ''), '/.*', ''), '^www\\.', '')".freeze

        # GET /api/v1/admin/link_previews/stats
        def stats
          links = PostMedium.links_with_removed.reorder('')

          total = links.count
          recent_count = links.where('post_media.created_at >= ?', 7.days.ago).count
          removed_count = links.where.not(removed_at: nil).count

          unique_domains = links.select("DISTINCT #{DOMAIN_EXPR}").count

          top = links
                  .select("#{DOMAIN_EXPR} AS domain, COUNT(*) AS cnt")
                  .group('domain')
                  .order('cnt DESC')
                  .limit(1)
                  .first

          top_link = links
                       .select("media_url AS url, COUNT(*) AS cnt, (array_agg(post_media.media_data->>'title' ORDER BY post_media.created_at DESC))[1] AS title")
                       .group('media_url')
                       .order('cnt DESC')
                       .limit(1)
                       .first

          total_clicks = LinkClick.count
          blacklisted_count = BlacklistedDomain.count
          broken_links_count = LinkHealthCheck.broken.count
          suspicious_count = links.where(flagged_suspicious: true).count
          reported_domains_count = LinkReport.pending.select(:domain).distinct.count

          render json: {
            total: total,
            unique_domains: unique_domains,
            recent_count: recent_count,
            removed_count: removed_count,
            total_clicks: total_clicks,
            blacklisted_count: blacklisted_count,
            broken_links_count: broken_links_count,
            suspicious_count: suspicious_count,
            reported_domains_count: reported_domains_count,
            top_domain: top ? { domain: top.domain, posts_count: top.cnt } : nil,
            top_link: top_link ? { url: top_link.url, title: top_link.title, share_count: top_link.cnt } : nil
          }
        end

        # GET /api/v1/admin/link_previews
        def index
          links = PostMedium.links_with_removed.reorder('')

          if params[:date_from].present?
            if (dt = safe_parse_datetime(params[:date_from]))
              links = links.where('post_media.created_at >= ?', dt)
            elsif (date = safe_parse_date(params[:date_from]))
              links = links.where('post_media.created_at >= ?', date.beginning_of_day)
            end
          end
          if params[:date_to].present?
            if (dt = safe_parse_datetime(params[:date_to]))
              links = links.where('post_media.created_at <= ?', dt)
            elsif (date = safe_parse_date(params[:date_to]))
              links = links.where('post_media.created_at <= ?', date.end_of_day)
            end
          end

          base = links
                   .select(
                     "#{DOMAIN_EXPR} AS domain",
                     'COUNT(*) AS posts_count',
                     'MIN(post_media.created_at) AS first_seen',
                     'MAX(post_media.created_at) AS last_seen',
                     "(array_agg(post_media.media_data->>'title' ORDER BY post_media.created_at DESC))[1] AS sample_title"
                   )
                   .group(Arel.sql(DOMAIN_EXPR))

          if params[:search].present?
            search_term = ActiveRecord::Base.connection.quote("%#{ActiveRecord::Base.sanitize_sql_like(params[:search])}%")
            base = base.having(Arel.sql("#{DOMAIN_EXPR} ILIKE #{search_term}"))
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

          # Domain başına tıklama sayıları
          domain_names = domains.map(&:domain)
          click_domain_expr = "regexp_replace(regexp_replace(regexp_replace(url, '^https?://', ''), '/.*', ''), '^www\\.', '')"
          clicks_by_domain = if domain_names.any?
                               quoted = domain_names.map { |d| ActiveRecord::Base.connection.quote(d) }.join(',')
                               LinkClick
                                 .where(Arel.sql("#{click_domain_expr} IN (#{quoted})"))
                                 .group(Arel.sql(click_domain_expr))
                                 .count
                             else
                               {}
                             end

          blacklisted_set = BlacklistedDomain.where(domain: domain_names).pluck(:domain).to_set

          render json: {
            domains: domains.map { |d|
              {
                domain: d.domain,
                posts_count: d.posts_count,
                first_seen: d.first_seen,
                last_seen: d.last_seen,
                sample_title: d.sample_title,
                click_count: clicks_by_domain[d.domain] || 0,
                is_blacklisted: blacklisted_set.include?(d.domain)
              }
            },
            meta: {
              current_page: page,
              total_pages: total_pages,
              total_count: total_count
            }
          }
        end

        # GET /api/v1/admin/link_previews/domain_stats?domain=example.com
        def domain_stats
          return render(json: { error: 'domain is required' }, status: :bad_request) if params[:domain].blank?

          scope = domain_scope(params[:domain])

          total_posts = scope.count
          unique_links = scope.distinct.count(:media_url)
          recent_count = scope.where('post_media.created_at >= ?', 7.days.ago).count
          removed_count = scope.where.not(removed_at: nil).count

          top_link = scope
                       .select("media_url AS url, COUNT(*) AS cnt, (array_agg(post_media.media_data->>'title' ORDER BY post_media.created_at DESC))[1] AS title")
                       .group('media_url')
                       .order('cnt DESC')
                       .limit(1)
                       .first

          domain_urls = scope.distinct.pluck(:media_url)
          total_clicks = domain_urls.any? ? LinkClick.where(url: domain_urls).count : 0

          is_blacklisted = BlacklistedDomain.exists?(domain: params[:domain])

          render json: {
            total_posts: total_posts,
            unique_links: unique_links,
            recent_count: recent_count,
            removed_count: removed_count,
            total_clicks: total_clicks,
            is_blacklisted: is_blacklisted,
            top_link: top_link ? { url: top_link.url, title: top_link.title, share_count: top_link.cnt } : nil
          }
        end

        # GET /api/v1/admin/link_previews/domain_links?domain=example.com
        def domain_links
          return render(json: { error: 'domain is required' }, status: :bad_request) if params[:domain].blank?

          render json: build_grouped_links(domain_scope(params[:domain]))
        end

        # GET /api/v1/admin/link_previews/all_links
        def all_links
          scope = PostMedium.links_with_removed.reorder('')

          render json: build_grouped_links(scope)
        end

        # DELETE /api/v1/admin/link_previews/remove_link
        def remove_link
          return render(json: { error: 'url is required' }, status: :bad_request) if params[:url].blank?

          records = PostMedium.links_with_removed.reorder('').where(media_url: params[:url], removed_at: nil)
          first_record = records.first

          if first_record.nil?
            return render(json: { error: 'No active links found for this URL' }, status: :not_found)
          end

          count = records.update_all(removed_at: Time.current)
          log_admin_action('remove_link', first_record)

          render json: { message: 'Link removed', removed_count: count }
        end

        # DELETE /api/v1/admin/link_previews/bulk_remove_links
        def bulk_remove_links
          urls = params[:urls]
          return render(json: { error: 'urls is required' }, status: :bad_request) if urls.blank?

          records = PostMedium.links_with_removed.reorder('').where(media_url: urls, removed_at: nil)
          first_record = records.first

          if first_record.nil?
            return render(json: { error: 'No active links found' }, status: :not_found)
          end

          count = records.update_all(removed_at: Time.current)
          log_admin_action('bulk_remove_links', first_record)

          render json: { message: "#{count} links removed", removed_count: count }
        end

        # GET /api/v1/admin/link_previews/blacklist
        def blacklist
          scope = BlacklistedDomain.includes(:admin_user).order(created_at: :desc)

          if params[:search].present?
            search_term = "%#{ActiveRecord::Base.sanitize_sql_like(params[:search])}%"
            scope = scope.where('domain ILIKE ?', search_term)
          end

          total_count = scope.count
          page = [params[:page].to_i, 1].max
          per_page = 20
          total_pages = (total_count.to_f / per_page).ceil

          domains = scope.limit(per_page).offset((page - 1) * per_page)

          render json: {
            domains: domains.map { |d|
              {
                id: d.id,
                domain: d.domain,
                reason: d.reason,
                admin_user: { id: d.admin_user.id, username: d.admin_user.username },
                created_at: d.created_at
              }
            },
            meta: {
              current_page: page,
              total_pages: total_pages,
              total_count: total_count
            }
          }
        end

        # POST /api/v1/admin/link_previews/blacklist
        def add_blacklist
          domain = params[:domain].to_s.strip.downcase
          return render(json: { error: 'domain is required' }, status: :bad_request) if domain.blank?

          record = BlacklistedDomain.new(
            domain: domain,
            reason: params[:reason].presence,
            admin_user: current_user
          )

          unless record.save
            return render(json: { error: record.errors.full_messages.join(', ') }, status: :unprocessable_entity)
          end

          # Soft-delete all existing link previews for this domain
          domain_term = ActiveRecord::Base.connection.quote(domain)
          removed = PostMedium.links_with_removed.reorder('')
                      .where(Arel.sql("#{DOMAIN_EXPR} = #{domain_term}"))
                      .where(removed_at: nil)
                      .update_all(removed_at: Time.current)

          log_admin_action('add_blacklist', record)

          render json: {
            message: 'Domain blacklisted',
            domain: {
              id: record.id,
              domain: record.domain,
              reason: record.reason,
              admin_user: { id: current_user.id, username: current_user.username },
              created_at: record.created_at
            },
            removed_links: removed
          }
        end

        # DELETE /api/v1/admin/link_previews/remove_blacklist
        def remove_blacklist
          domain = params[:domain].to_s.strip.downcase
          return render(json: { error: 'domain is required' }, status: :bad_request) if domain.blank?

          record = BlacklistedDomain.find_by(domain: domain)
          return render(json: { error: 'Domain not found in blacklist' }, status: :not_found) unless record

          log_admin_action('remove_blacklist', record)
          record.destroy!

          render json: { message: 'Domain removed from blacklist' }
        end

        # POST /api/v1/admin/link_previews/restore_link
        def restore_link
          return render(json: { error: 'url is required' }, status: :bad_request) if params[:url].blank?

          records = PostMedium.links_with_removed.reorder('').where(media_url: params[:url]).where.not(removed_at: nil)
          first_record = records.first

          if first_record.nil?
            return render(json: { error: 'No removed links found for this URL' }, status: :not_found)
          end

          count = records.update_all(removed_at: nil)
          log_admin_action('restore_link', first_record)

          render json: { message: 'Link restored', restored_count: count }
        end

        # GET /api/v1/admin/link_previews/suspicious_links
        def suspicious_links
          scope = PostMedium.links_with_removed.reorder('').where(flagged_suspicious: true)

          if params[:search].present?
            search_term = "%#{ActiveRecord::Base.sanitize_sql_like(params[:search])}%"
            scope = scope.where(
              "media_url ILIKE :q OR post_media.media_data->>'title' ILIKE :q",
              q: search_term
            )
          end

          base = scope.select(
            'media_url AS url',
            'COUNT(*) AS share_count',
            "(array_agg(post_media.media_data->>'title' ORDER BY post_media.created_at DESC))[1] AS title",
            "(array_agg(post_media.media_data->>'description' ORDER BY post_media.created_at DESC))[1] AS description",
            "(array_agg(post_media.suspicious_reasons ORDER BY post_media.created_at DESC))[1] AS reasons",
            "#{DOMAIN_EXPR} AS domain",
            'MAX(post_media.created_at) AS last_shared',
            'bool_or(post_media.removed_at IS NOT NULL) AS is_removed'
          ).group('media_url')

          ordered = case params[:sort_by]
                    when 'newest' then base.order('last_shared DESC')
                    when 'oldest' then base.order('last_shared ASC')
                    when 'name' then base.order('url ASC')
                    else base.order('share_count DESC, last_shared DESC')
                    end

          page = [params[:page].to_i, 1].max
          per_page = 20
          count_sql = "SELECT COUNT(*) FROM (#{base.to_sql}) AS subquery"
          total_count = ActiveRecord::Base.connection.select_value(count_sql).to_i
          total_pages = (total_count.to_f / per_page).ceil

          grouped = ordered.limit(per_page).offset((page - 1) * per_page)

          urls = grouped.map(&:url)

          # Her URL için post'ları topla
          all_media = PostMedium.links_with_removed.reorder('')
                        .where(media_url: urls)
                        .includes(post: :user)
                        .order(created_at: :desc)
          media_by_url = all_media.group_by(&:media_url)

          render json: {
            links: grouped.map { |g|
              posts = (media_by_url[g.url] || []).filter_map { |m|
                next unless m.post
                {
                  id: m.post.id,
                  short_code: m.post.short_code,
                  content: m.post.content.truncate(100),
                  username: m.post.user&.username,
                  created_at: m.created_at
                }
              }
              {
                url: g.url,
                title: g.title,
                description: g.description,
                share_count: g.share_count,
                domain: g.domain,
                is_removed: g.is_removed,
                reasons: g.reasons,
                posts: posts
              }
            },
            meta: {
              current_page: page,
              total_pages: total_pages,
              total_count: total_count
            }
          }
        end

        # GET /api/v1/admin/link_previews/broken_links
        def broken_links
          scope = LinkHealthCheck.broken.order(last_checked_at: :desc)

          if params[:search].present?
            search_term = "%#{ActiveRecord::Base.sanitize_sql_like(params[:search])}%"
            scope = scope.where('url ILIKE ?', search_term)
          end

          total_count = scope.count
          page = [params[:page].to_i, 1].max
          per_page = 20
          total_pages = (total_count.to_f / per_page).ceil

          checks = scope.limit(per_page).offset((page - 1) * per_page)

          # Her kırık URL için post sayısı
          urls = checks.map(&:url)
          posts_counts = if urls.any?
                           PostMedium.links_with_removed.reorder('')
                             .where(media_url: urls, removed_at: nil)
                             .group(:media_url).count
                         else
                           {}
                         end

          render json: {
            links: checks.map { |c|
              domain = begin
                         URI.parse(c.url).host&.sub(/\Awww\./, '')
                       rescue URI::InvalidURIError
                         nil
                       end
              {
                url: c.url,
                domain: domain,
                status_code: c.status_code,
                error_message: c.error_message,
                last_checked_at: c.last_checked_at,
                check_count: c.check_count,
                posts_count: posts_counts[c.url] || 0
              }
            },
            meta: {
              current_page: page,
              total_pages: total_pages,
              total_count: total_count
            }
          }
        end

        # GET /api/v1/admin/link_previews/link_reports
        def link_reports
          base = LinkReport.all
          base = base.where(status: params[:status]) if params[:status].present? && LinkReport::STATUSES.include?(params[:status])

          if params[:search].present?
            search_term = "%#{ActiveRecord::Base.sanitize_sql_like(params[:search])}%"
            base = base.where('domain ILIKE ?', search_term)
          end

          grouped = base.group(:domain)
            .select(
              'domain',
              'COUNT(*) AS reports_count',
              "COUNT(*) FILTER (WHERE status = 'pending') AS pending_count",
              'COUNT(DISTINCT reporter_id) AS unique_reporters',
              'MAX(created_at) AS last_reported_at',
              "array_agg(DISTINCT reason) AS reasons_arr"
            )
            .order(Arel.sql("COUNT(*) FILTER (WHERE status = 'pending') DESC, COUNT(DISTINCT reporter_id) DESC"))

          page = [params[:page].to_i, 1].max
          per_page = 20
          count_sql = "SELECT COUNT(*) FROM (#{base.select('DISTINCT domain').to_sql}) AS subquery"
          total_count = ActiveRecord::Base.connection.select_value(count_sql).to_i
          total_pages = (total_count.to_f / per_page).ceil
          items = grouped.offset((page - 1) * per_page).limit(per_page)

          domain_names = items.map(&:domain)
          blacklisted_set = BlacklistedDomain.where(domain: domain_names).pluck(:domain).to_set

          render json: {
            domains: items.map { |item|
              {
                domain: item.domain,
                reports_count: item.reports_count,
                pending_count: item.pending_count,
                unique_reporters: item.unique_reporters,
                last_reported_at: item.last_reported_at,
                reasons: item.reasons_arr,
                is_blacklisted: blacklisted_set.include?(item.domain)
              }
            },
            meta: { current_page: page, total_pages: total_pages, total_count: total_count }
          }
        end

        # POST /api/v1/admin/link_previews/resolve_link_reports
        def resolve_link_reports
          domain = params[:domain].to_s.strip
          return render(json: { error: 'domain is required' }, status: :bad_request) if domain.blank?

          reports = LinkReport.pending.where(domain: domain)
          count = reports.count
          return render(json: { error: 'No pending reports' }, status: :unprocessable_entity) if count.zero?

          now = Time.current
          reports.update_all(status: 'resolved', resolved_by_id: current_user.id, resolved_at: now, updated_at: now)

          log_admin_action('resolve_link_reports', LinkReport.find_by(domain: domain) || LinkReport.new)

          render json: { message: "#{count} link reports resolved", resolved_count: count }
        end

        # POST /api/v1/admin/link_previews/dismiss_link_reports
        def dismiss_link_reports
          domain = params[:domain].to_s.strip
          return render(json: { error: 'domain is required' }, status: :bad_request) if domain.blank?

          reports = LinkReport.pending.where(domain: domain)
          count = reports.count
          return render(json: { error: 'No pending reports' }, status: :unprocessable_entity) if count.zero?

          now = Time.current
          reports.update_all(status: 'dismissed', resolved_by_id: current_user.id, resolved_at: now, updated_at: now)

          log_admin_action('dismiss_link_reports', LinkReport.find_by(domain: domain) || LinkReport.new)

          render json: { message: "#{count} link reports dismissed", dismissed_count: count }
        end

        # GET /api/v1/admin/link_previews/export_csv?type=domains|links|blacklist|reports|suspicious|broken
        def export_csv
          require 'csv'

          type = params[:type].to_s
          csv_data, filename = case type
                               when 'links'     then export_links_csv
                               when 'blacklist'  then export_blacklist_csv
                               when 'reports'    then export_reports_csv
                               when 'suspicious' then export_suspicious_csv
                               when 'broken'     then export_broken_csv
                               else export_domains_csv
                               end

          AdminActionLog.create(
            admin_user: current_user,
            action: 'export_csv',
            target_type: 'LinkPreview',
            target_id: 0,
            target_label: "export #{type.presence || 'domains'}",
            ip_address: request.remote_ip
          )

          send_data "\xEF\xBB\xBF" + csv_data,
                    filename: "#{filename}_#{Date.current.iso8601}.csv",
                    type: 'text/csv; charset=utf-8',
                    disposition: 'attachment'
        end

        private

        def domain_scope(domain)
          domain_term = ActiveRecord::Base.connection.quote(domain)
          PostMedium.links_with_removed.reorder('')
            .where(Arel.sql("#{DOMAIN_EXPR} = #{domain_term}"))
        end

        def build_grouped_links(scope)
          case params[:status]
          when 'active'
            scope = scope.where(removed_at: nil)
          when 'removed'
            scope = scope.where.not(removed_at: nil)
          when 'suspicious'
            scope = scope.where(flagged_suspicious: true)
          when 'blacklisted'
            scope = scope.where(Arel.sql("#{DOMAIN_EXPR} IN (SELECT domain FROM blacklisted_domains)"))
          when 'broken'
            scope = scope.where(media_url: LinkHealthCheck.broken.select(:url))
          end

          if params[:search].present?
            search_term = "%#{ActiveRecord::Base.sanitize_sql_like(params[:search])}%"
            scope = scope.where(
              "media_url ILIKE :q OR post_media.media_data->>'title' ILIKE :q",
              q: search_term
            )
          end

          if params[:date_from].present?
            if (dt = safe_parse_datetime(params[:date_from]))
              scope = scope.where('post_media.created_at >= ?', dt)
            elsif (date = safe_parse_date(params[:date_from]))
              scope = scope.where('post_media.created_at >= ?', date.beginning_of_day)
            end
          end
          if params[:date_to].present?
            if (dt = safe_parse_datetime(params[:date_to]))
              scope = scope.where('post_media.created_at <= ?', dt)
            elsif (date = safe_parse_date(params[:date_to]))
              scope = scope.where('post_media.created_at <= ?', date.end_of_day)
            end
          end

          base = scope.select(
            'media_url AS url',
            'COUNT(*) AS share_count',
            "(array_agg(post_media.media_data->>'title' ORDER BY post_media.created_at DESC))[1] AS title",
            "(array_agg(post_media.media_data->>'description' ORDER BY post_media.created_at DESC))[1] AS description",
            "(array_agg(post_media.media_data->>'image_url' ORDER BY post_media.created_at DESC))[1] AS image_url",
            "#{DOMAIN_EXPR} AS domain",
            'MAX(post_media.created_at) AS last_shared',
            'bool_or(post_media.removed_at IS NOT NULL) AS is_removed',
            'bool_or(post_media.flagged_suspicious) AS flagged_suspicious',
            "(array_agg(post_media.suspicious_reasons ORDER BY post_media.created_at DESC) FILTER (WHERE post_media.flagged_suspicious = true))[1] AS suspicious_reasons"
          ).group('media_url')

          ordered = case params[:sort_by]
                    when 'newest' then base.order('last_shared DESC')
                    when 'oldest' then base.order('last_shared ASC')
                    when 'name' then base.order('url ASC')
                    else base.order('share_count DESC, last_shared DESC')
                    end

          page = [params[:page].to_i, 1].max
          per_page = 20
          count_sql = "SELECT COUNT(*) FROM (#{base.to_sql}) AS subquery"
          total_count = ActiveRecord::Base.connection.select_value(count_sql).to_i
          total_pages = (total_count.to_f / per_page).ceil

          grouped = ordered.limit(per_page).offset((page - 1) * per_page)

          urls = grouped.map(&:url)
          clicks_by_url = LinkClick.where(url: urls).group(:url).count
          health_by_url = LinkHealthCheck.where(url: urls).index_by(&:url)

          all_media = PostMedium.links_with_removed.reorder('')
                        .where(media_url: urls)
                        .includes(post: :user)
                        .order(created_at: :desc)
          media_by_url = all_media.group_by(&:media_url)

          {
            links: grouped.map { |g|
              posts = (media_by_url[g.url] || []).filter_map { |m|
                next unless m.post
                {
                  id: m.post.id,
                  short_code: m.post.short_code,
                  content: m.post.content.truncate(100),
                  username: m.post.user&.username,
                  created_at: m.created_at
                }
              }
              health = health_by_url[g.url]
              data = {
                url: g.url,
                title: g.title,
                description: g.description,
                image_url: g.image_url,
                share_count: g.share_count,
                domain: g.domain,
                is_removed: g.is_removed,
                click_count: clicks_by_url[g.url] || 0,
                health_status: health ? { healthy: health.healthy, status_code: health.status_code, error_message: health.error_message, last_checked_at: health.last_checked_at } : nil,
                posts: posts
              }
              if g.flagged_suspicious
                data[:flagged_suspicious] = true
                data[:suspicious_reasons] = g.suspicious_reasons || []
              end
              data
            },
            meta: {
              current_page: page,
              total_pages: total_pages,
              total_count: total_count
            }
          }
        end

        # CSV builders
        def export_domains_csv
          links = PostMedium.links_with_removed.reorder('')
          domains = links
            .select(
              "#{DOMAIN_EXPR} AS domain",
              'COUNT(*) AS posts_count',
              'MIN(post_media.created_at) AS first_seen',
              'MAX(post_media.created_at) AS last_seen'
            )
            .group(Arel.sql(DOMAIN_EXPR))
            .order('posts_count DESC')

          domain_names = domains.map(&:domain)
          click_expr = "regexp_replace(regexp_replace(regexp_replace(url, '^https?://', ''), '/.*', ''), '^www\\.', '')"
          clicks = domain_names.any? ? LinkClick.where(Arel.sql("#{click_expr} IN (#{domain_names.map { |d| ActiveRecord::Base.connection.quote(d) }.join(',')})")).group(Arel.sql(click_expr)).count : {}
          blacklisted = BlacklistedDomain.where(domain: domain_names).pluck(:domain).to_set

          csv = CSV.generate do |row|
            row << ['Domain', 'Posts', 'Clicks', 'Blacklisted', 'First Seen', 'Last Seen']
            domains.each do |d|
              row << [d.domain, d.posts_count, clicks[d.domain] || 0, blacklisted.include?(d.domain) ? 'Yes' : 'No', d.first_seen, d.last_seen]
            end
          end
          [csv, 'link_domains']
        end

        def export_links_csv
          links = PostMedium.links_with_removed.reorder('')
            .select(
              'media_url AS url',
              'COUNT(*) AS share_count',
              "(array_agg(post_media.media_data->>'title' ORDER BY post_media.created_at DESC))[1] AS title",
              "#{DOMAIN_EXPR} AS domain",
              'MAX(post_media.created_at) AS last_shared',
              'bool_or(post_media.removed_at IS NOT NULL) AS is_removed',
              'bool_or(post_media.flagged_suspicious) AS flagged_suspicious'
            )
            .group('media_url')
            .order('share_count DESC')
            .limit(5000)

          urls = links.map(&:url)
          clicks = LinkClick.where(url: urls).group(:url).count
          health = LinkHealthCheck.where(url: urls).index_by(&:url)

          csv = CSV.generate do |row|
            row << ['URL', 'Domain', 'Title', 'Shares', 'Clicks', 'Removed', 'Suspicious', 'Healthy', 'Status Code', 'Last Shared']
            links.each do |l|
              h = health[l.url]
              row << [l.url, l.domain, l.title, l.share_count, clicks[l.url] || 0, l.is_removed ? 'Yes' : 'No', l.flagged_suspicious ? 'Yes' : 'No', h&.healthy? ? 'Yes' : (h ? 'No' : ''), h&.status_code, l.last_shared]
            end
          end
          [csv, 'link_previews']
        end

        def export_blacklist_csv
          domains = BlacklistedDomain.includes(:admin_user).order(created_at: :desc)

          csv = CSV.generate do |row|
            row << ['Domain', 'Reason', 'Added By', 'Added At']
            domains.each do |d|
              row << [d.domain, d.reason, d.admin_user&.username, d.created_at]
            end
          end
          [csv, 'blacklisted_domains']
        end

        def export_reports_csv
          reports = LinkReport.order(created_at: :desc).includes(:reporter, :resolved_by).limit(5000)

          csv = CSV.generate do |row|
            row << ['URL', 'Domain', 'Reason', 'Description', 'Status', 'Reporter', 'Resolved By', 'Created At', 'Resolved At']
            reports.each do |r|
              row << [r.url, r.domain, r.reason, r.description, r.status, r.reporter&.username, r.resolved_by&.username, r.created_at, r.resolved_at]
            end
          end
          [csv, 'link_reports']
        end

        def export_suspicious_csv
          media = PostMedium.links.reorder('').where(flagged_suspicious: true)
            .select(
              'media_url AS url',
              'COUNT(*) AS share_count',
              "(array_agg(post_media.media_data->>'title' ORDER BY post_media.created_at DESC))[1] AS title",
              "#{DOMAIN_EXPR} AS domain",
              "(array_agg(post_media.suspicious_reasons ORDER BY post_media.created_at DESC))[1] AS reasons"
            )
            .group('media_url')
            .order('share_count DESC')

          csv = CSV.generate do |row|
            row << ['URL', 'Domain', 'Title', 'Shares', 'Reasons']
            media.each do |m|
              reasons = m.reasons.is_a?(Array) ? m.reasons.join(', ') : m.reasons.to_s
              row << [m.url, m.domain, m.title, m.share_count, reasons]
            end
          end
          [csv, 'suspicious_links']
        end

        def export_broken_csv
          checks = LinkHealthCheck.broken.order(last_checked_at: :desc)

          csv = CSV.generate do |row|
            row << ['URL', 'Status Code', 'Error', 'Redirect Count', 'Check Count', 'Last Checked']
            checks.each do |c|
              row << [c.url, c.status_code, c.error_message, c.redirect_count, c.check_count, c.last_checked_at]
            end
          end
          [csv, 'broken_links']
        end
      end
    end
  end
end
