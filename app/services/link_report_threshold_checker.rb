class LinkReportThresholdChecker
  DOMAIN_THRESHOLD = 3
  URL_AUTO_REMOVE_THRESHOLD = 10
  MIN_ACCOUNT_AGE = 30.days
  DOMAIN_EXPR = "regexp_replace(regexp_replace(regexp_replace(media_url, '^https?://', ''), '/.*', ''), '^www\\.', '')".freeze

  def self.check!(link_report)
    new(link_report).perform
  end

  def initialize(link_report)
    @link_report = link_report
    @url = link_report.url
    @domain = link_report.domain
  end

  def perform
    return if @domain.blank?
    return if BlacklistedDomain.exists?(domain: @domain)

    check_url_auto_remove!
    check_domain_threshold!
  end

  private

  # URL-level: 10+ unique mature reporters → auto soft-remove
  def check_url_auto_remove!
    return unless url_threshold_reached?

    auto_remove_url_links!
    notify_admins_auto_remove!
  end

  # Domain-level: 3+ unique reporters → flag suspicious + notify
  def check_domain_threshold!
    return unless domain_threshold_reached?

    flag_all_domain_links!
    notify_admins_domain!
  end

  def eligible_reporters(scope)
    scope.pending
         .joins("INNER JOIN users ON users.id = link_reports.reporter_id")
         .where("users.created_at <= ?", MIN_ACCOUNT_AGE.ago)
  end

  def url_threshold_reached?
    eligible_reporters(LinkReport.where(url: @url))
      .distinct
      .count(:reporter_id) >= URL_AUTO_REMOVE_THRESHOLD
  end

  def domain_threshold_reached?
    eligible_reporters(LinkReport.where(domain: @domain))
      .distinct
      .count(:reporter_id) >= DOMAIN_THRESHOLD
  end

  def auto_remove_url_links!
    PostMedium.links_with_removed.reorder('')
      .where(media_url: @url)
      .where(removed_at: nil)
      .find_each do |medium|
        existing_reasons = medium.suspicious_reasons || []
        medium.update!(
          removed_at: Time.current,
          flagged_suspicious: true,
          suspicious_reasons: (existing_reasons + ['auto_removed_by_reports']).uniq
        )
      end
  end

  def flag_all_domain_links!
    domain_quoted = ActiveRecord::Base.connection.quote(@domain)

    PostMedium.links.reorder('')
      .where(Arel.sql("#{DOMAIN_EXPR} = #{domain_quoted}"))
      .where(flagged_suspicious: false)
      .find_each do |medium|
        existing_reasons = medium.suspicious_reasons || []
        medium.update!(
          flagged_suspicious: true,
          suspicious_reasons: (existing_reasons + ['user_reported']).uniq
        )
      end
  end

  def notify_admins_auto_remove!
    admin_users = User.where(is_admin: true)
    return if admin_users.empty?

    reporter_count = eligible_reporters(LinkReport.where(url: @url)).distinct.count(:reporter_id)

    admin_users.find_each do |admin|
      Notification.create!(
        recipient: admin,
        actor: @link_report.reporter,
        notifiable: @link_report,
        notification_type: 'link_auto_removed',
        content: "#{@url} linki #{reporter_count} kullanıcı raporu ile otomatik kaldırıldı"
      )
      admin.invalidate_unread_notifications_cache! if admin.respond_to?(:invalidate_unread_notifications_cache!)
    end
  end

  def notify_admins_domain!
    admin_users = User.where(is_admin: true)
    return if admin_users.empty?

    reporter_count = eligible_reporters(LinkReport.where(domain: @domain)).distinct.count(:reporter_id)

    admin_users.find_each do |admin|
      Notification.create!(
        recipient: admin,
        actor: @link_report.reporter,
        notifiable: @link_report,
        notification_type: 'domain_report_threshold',
        content: "#{@domain} domaini #{reporter_count} kullanıcı tarafından şüpheli olarak raporlandı"
      )
      admin.invalidate_unread_notifications_cache! if admin.respond_to?(:invalidate_unread_notifications_cache!)
    end
  end
end
