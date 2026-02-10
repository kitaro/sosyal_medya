module GeoLocatable
  extend ActiveSupport::Concern

  private

  def get_country_from_ip(ip)
    # TODO: Implement with a GeoIP library (e.g., maxminddb gem)
    #   gem 'maxminddb'
    #   result = MaxMindDB.new('db/GeoLite2-City.mmdb').lookup(ip)
    #   result&.country&.iso_code || 'Unknown'
    Rails.logger.warn("GeoLocatable: get_country_from_ip not implemented, returning placeholder for IP=#{ip}")
    'Unknown'
  end

  def get_city_from_ip(ip)
    # TODO: Implement with a GeoIP library
    Rails.logger.warn("GeoLocatable: get_city_from_ip not implemented, returning placeholder for IP=#{ip}")
    'Unknown'
  end
end
