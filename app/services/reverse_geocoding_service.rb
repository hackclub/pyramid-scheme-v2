class ReverseGeocodingService
  require 'net/http'
  require 'json'
  
  def self.reverse_geocode(latitude, longitude)
    uri = URI("https://nominatim.openstreetmap.org/reverse")
    uri.query = URI.encode_www_form({
      lat: latitude,
      lon: longitude,
      format: 'json',
      addressdetails: 1
    })
    
    response = Net::HTTP.get_response(uri)
    
    if response.is_a?(Net::HTTPSuccess)
      data = JSON.parse(response.body)
      parse_response(data)
    else
      Rails.logger.error "Reverse geocoding failed: #{response.code} - #{response.message}"
      default_result
    end
  rescue => e
    Rails.logger.error "Reverse geocoding error: #{e.message}"
    default_result
  end
  
  private
  
  def self.parse_response(data)
    # The geocoder API should return address components
    # This structure may need adjustment based on the actual API response
    {
      address: extract_address(data),
      city: extract_city(data),
      state: extract_state(data),
      country: extract_country(data)
    }
  end
  
  def self.extract_address(data)
    # Try to build a full address from components
    address_parts = data.dig('address') || {}
    components = []
    components << address_parts['house_number'] if address_parts['house_number']
    components << address_parts['road'] if address_parts['road']
    components.join(' ').presence || data['display_name']&.split(',')&.first
  end
  
  def self.extract_city(data)
    address_parts = data.dig('address') || {}
    address_parts['city'] || 
    address_parts['town'] || 
    address_parts['village'] || 
    address_parts['municipality'] ||
    address_parts['county']
  end
  
  def self.extract_state(data)
    address_parts = data.dig('address') || {}
    address_parts['state'] || 
    address_parts['province'] || 
    address_parts['region']
  end
  
  def self.extract_country(data)
    address_parts = data.dig('address') || {}
    address_parts['country'] || 
    address_parts['country_code']&.upcase
  end
  
  def self.default_result
    {
      address: nil,
      city: nil,
      state: nil,
      country: nil
    }
  end
end
