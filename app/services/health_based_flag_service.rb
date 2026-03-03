class HealthBasedFlagService
  UNHEALTHY_DOMAIN_THRESHOLD = 3
  DOMAIN_EXPR = "regexp_replace(regexp_replace(regexp_replace(media_url, '^https?://', ''), '/.*', ''), '^www\\.', '')".freeze
  HEALTH_DOMAIN_EXPR = "regexp_replace(regexp_replace(regexp_replace(url, '^https?://', ''), '/.*', ''), '^www\\.', '')".freeze

  def self.check!(health_check)
    new(health_check).perform
  end

  def initialize(health_check)
    @health_check = health_check
    @url = health_check.url
    @domain = BlacklistedDomain.extract_domain(@url)
  end

  def perform
    check_excessive_redirects!
    check_unhealthy_domain!
  end

  private

  # URL seviyesi: redirect_count > 3 → şüpheli
  def check_excessive_redirects!
    return unless @health_check.redirect_count > LinkHealthCheckJob::MAX_REDIRECTS

    flag_url_links!('excessive_redirects')
  end

  # Domain seviyesi: 3+ farklı broken URL → domain şüpheli
  def check_unhealthy_domain!
    return if @domain.blank?
    return if @health_check.healthy?
    return unless domain_unhealthy?

    flag_domain_links!('unhealthy_domain')
  end

  def domain_unhealthy?
    domain_quoted = ActiveRecord::Base.connection.quote(@domain)

    LinkHealthCheck.broken
      .where(Arel.sql("#{HEALTH_DOMAIN_EXPR} = #{domain_quoted}"))
      .count >= UNHEALTHY_DOMAIN_THRESHOLD
  end

  def flag_url_links!(reason)
    PostMedium.links.reorder('')
      .where(media_url: @url)
      .where(flagged_suspicious: false)
      .find_each do |medium|
        existing_reasons = medium.suspicious_reasons || []
        medium.update!(
          flagged_suspicious: true,
          suspicious_reasons: (existing_reasons + [reason]).uniq
        )
      end
  end

  def flag_domain_links!(reason)
    domain_quoted = ActiveRecord::Base.connection.quote(@domain)

    PostMedium.links.reorder('')
      .where(Arel.sql("#{DOMAIN_EXPR} = #{domain_quoted}"))
      .where(flagged_suspicious: false)
      .find_each do |medium|
        existing_reasons = medium.suspicious_reasons || []
        medium.update!(
          flagged_suspicious: true,
          suspicious_reasons: (existing_reasons + [reason]).uniq
        )
      end
  end
end
