module GeoLocatable
  extend ActiveSupport::Concern

  private

  def get_country_from_ip(ip)
    # TODO: Implement with a GeoIP library (e.g., maxminddb gem)
    # Example:
    #   result = MaxMindDB.new('db/GeoLite2-City.mmdb').lookup(ip)
    #   result&.country&.iso_code || 'Unknown'
    'TR'
  end

  def get_city_from_ip(ip)
    # TODO: Implement with a GeoIP library
    'Unknown'
  end
end
