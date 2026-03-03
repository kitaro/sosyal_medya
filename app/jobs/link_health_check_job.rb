class LinkHealthCheckJob < ApplicationJob
  queue_as :default

  OPEN_TIMEOUT = 3
  READ_TIMEOUT = 5
  MAX_REDIRECTS = 3

  def perform(url)
    status_code, error_message, redirect_count = check_url(url)
    healthy = status_code.present? && status_code.between?(200, 399)

    record = LinkHealthCheck.find_or_initialize_by(url: url)
    record.assign_attributes(
      status_code: status_code,
      healthy: healthy,
      error_message: error_message,
      redirect_count: redirect_count.to_i,
      check_count: record.check_count + 1,
      last_checked_at: Time.current
    )
    record.save!

    HealthBasedFlagService.check!(record)
  rescue ActiveRecord::RecordNotUnique
    # Race condition — başka bir job zaten kaydetti, sorun yok
  end

  private

  def check_url(url, redirects = 0)
    return [nil, "Too many redirects", redirects] if redirects > MAX_REDIRECTS

    uri = URI.parse(url)
    return [nil, "Invalid scheme", redirects] unless %w[http https].include?(uri.scheme)

    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = (uri.scheme == 'https')
    http.open_timeout = OPEN_TIMEOUT
    http.read_timeout = READ_TIMEOUT

    # HEAD dene, bazı sunucular 405 dönerse GET dene
    response = http.request_head(uri.request_uri)

    if response.code.to_i == 405
      response = http.request_get(uri.request_uri)
    end

    code = response.code.to_i

    # Redirect takibi
    if [301, 302, 303, 307, 308].include?(code) && response['location']
      redirect_url = resolve_redirect(uri, response['location'])
      return check_url(redirect_url, redirects + 1)
    end

    [code, nil, redirects]
  rescue Net::OpenTimeout
    [nil, "Connection timeout", redirects]
  rescue Net::ReadTimeout
    [nil, "Read timeout", redirects]
  rescue OpenSSL::SSL::SSLError => e
    [nil, "SSL error: #{e.message.truncate(100)}", redirects]
  rescue SocketError => e
    [nil, "DNS/Socket error: #{e.message.truncate(100)}", redirects]
  rescue Errno::ECONNREFUSED
    [nil, "Connection refused", redirects]
  rescue Errno::ECONNRESET
    [nil, "Connection reset", redirects]
  rescue StandardError => e
    [nil, "Error: #{e.class.name} - #{e.message.truncate(100)}", redirects]
  end

  def resolve_redirect(original_uri, location)
    redirect_uri = URI.parse(location)
    # Relative redirect
    if redirect_uri.host.nil?
      redirect_uri = original_uri.merge(location)
    end
    redirect_uri.to_s
  end
end
