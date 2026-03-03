class SuspiciousDomainDetector
  Result = Struct.new(:suspicious, :reasons, keyword_init: true) do
    def suspicious? = suspicious
  end

  SAFE_RESULT = Result.new(suspicious: false, reasons: []).freeze

  SUSPICIOUS_TLDS = %w[tk ml ga cf gq xyz top buzz club icu cam monster rest].to_set.freeze

  URL_SHORTENERS = %w[
    bit.ly tinyurl.com t.co goo.gl ow.ly is.gd buff.ly cutt.ly
    rebrand.ly short.io v.gd tiny.cc clck.ru
  ].to_set.freeze

  def self.check(url)
    new(url).detect
  end

  def initialize(url)
    @url = url
    @uri = URI.parse(url)
    @host = @uri.host&.downcase
  rescue URI::InvalidURIError
    @host = nil
  end

  def detect
    return SAFE_RESULT if @host.blank?

    reasons = []
    reasons << 'suspicious_tld'       if suspicious_tld?
    reasons << 'url_shortener'        if url_shortener?
    reasons << 'homograph_attack'     if homograph_attack?
    reasons << 'ip_address_domain'    if ip_address_domain?
    reasons << 'excessive_subdomains' if excessive_subdomains?

    if reasons.any?
      Result.new(suspicious: true, reasons: reasons)
    else
      SAFE_RESULT
    end
  end

  private

  # Kontrol 1: TLD şüpheli listesinde mi?
  def suspicious_tld?
    tld = @host.split('.').last
    SUSPICIOUS_TLDS.include?(tld)
  end

  # Kontrol 2: Bilinen URL kısaltıcı mı?
  def url_shortener?
    domain = @host.sub(/\Awww\./, '')
    URL_SHORTENERS.include?(domain)
  end

  # Kontrol 3: Homograph saldırısı — domain'de non-ASCII veya punycode
  def homograph_attack?
    @host.match?(/[^\x00-\x7F]/) || @host.include?('xn--')
  end

  # Kontrol 4: IP adresi domain olarak kullanılmış mı?
  def ip_address_domain?
    # IPv4
    return true if @host.match?(/\A\d{1,3}\.\d{1,3}\.\d{1,3}\.\d{1,3}\z/)
    # IPv6
    return true if @host.include?(':') && @host.match?(/\A\[?[0-9a-f:]+\]?\z/i)
    false
  end

  # Kontrol 5: Aşırı subdomain (4'ten fazla parça)
  def excessive_subdomains?
    @host.split('.').length > 4
  end
end
