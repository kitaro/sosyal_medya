class LinkPreviewService
  TIMEOUT = 5
  MAX_BODY = 1.megabyte
  CACHE_TTL = 24.hours

  def self.fetch(url)
    return nil unless valid_url?(url)
    return nil if BlacklistedDomain.blocked?(url)

    cache_key = "link_preview:#{Digest::SHA256.hexdigest(url)}"
    Rails.cache.fetch(cache_key, expires_in: CACHE_TTL) do
      fetch_og_data(url)
    end
  end

  class << self
    private

    def valid_url?(url)
      uri = URI.parse(url)
      return false unless uri.is_a?(URI::HTTP) || uri.is_a?(URI::HTTPS)
      return false if uri.host.blank?

      true
    rescue URI::InvalidURIError
      false
    end

    def fetch_og_data(url)
      conn = Faraday.new do |f|
        f.options.timeout = TIMEOUT
        f.options.open_timeout = TIMEOUT
      end

      response = conn.get(url) do |req|
        req.headers['User-Agent'] = 'Mozilla/5.0 (compatible; LinkPreviewBot/1.0)'
        req.headers['Accept'] = 'text/html'
      end

      return nil unless response.success?

      body = response.body.to_s
      body = body.encode('UTF-8', invalid: :replace, undef: :replace, replace: '')
      return nil if body.bytesize > MAX_BODY

      doc = Nokogiri::HTML(body)

      {
        title: og_content(doc, 'og:title') || doc.at_css('title')&.text&.strip.presence,
        description: og_content(doc, 'og:description') || meta_content(doc, 'description'),
        image_url: og_content(doc, 'og:image'),
        site_name: og_content(doc, 'og:site_name'),
        url: og_content(doc, 'og:url') || url
      }.compact
    rescue Faraday::Error, Timeout::Error => e
      Rails.logger.warn "[LinkPreview] Fetch failed for #{url}: #{e.message}"
      nil
    end

    def og_content(doc, property)
      doc.at_css("meta[property='#{property}']")&.[]('content')&.strip.presence
    end

    def meta_content(doc, name)
      doc.at_css("meta[name='#{name}']")&.[]('content')&.strip.presence
    end
  end
end
