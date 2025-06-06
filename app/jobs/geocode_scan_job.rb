class GeocodeScanJob < ApplicationJob
  queue_as :default

  def perform(visit_id)
    visit = Visit.find_by(id: visit_id)
    return unless visit
    return if visit.geocoded_at.present? # Already geocoded
    
    # Skip geocoding for private/bogon IP addresses
    if private_ip?(visit.ip_address)
      visit.update!(geocoded_at: Time.current)
      Rails.logger.info "Skipped geocoding for private IP #{visit.ip_address}: visit #{visit.id}"
      return
    end
    
    begin
      response = fetch_geocoding_data(visit.ip_address.to_s)
      
      if response && response['lat'] && response['lng']
        visit.update!(
          latitude: response['lat'],
          longitude: response['lng'],
          city: response['city'],
          region: response['region'],
          country_name: response['country_name'],
          country_code: response['country_code'],
          postal_code: response['postal_code'],
          timezone: response['timezone'],
          org: response['org'],
          geocoded_at: Time.current
        )
        
        Rails.logger.info "Successfully geocoded visit #{visit.id}: #{response['city']}, #{response['country_name']}"
      else
        Rails.logger.warn "Failed to geocode visit #{visit.id}: Invalid response"
      end
      
    rescue => e
      Rails.logger.error "Error geocoding visit #{visit.id}: #{e.message}"
      # Optionally mark as failed or retry later
    end
  end
  
  private
  
  def private_ip?(ip_address)
    # Check if IP is private/internal/bogon
    ip = ip_address.is_a?(IPAddr) ? ip_address : IPAddr.new(ip_address.to_s)
    
    # RFC 1918 private ranges
    private_ranges = [
      IPAddr.new('10.0.0.0/8'),      # 10.0.0.0 - 10.255.255.255
      IPAddr.new('172.16.0.0/12'),   # 172.16.0.0 - 172.31.255.255  
      IPAddr.new('192.168.0.0/16'),  # 192.168.0.0 - 192.168.255.255
      IPAddr.new('127.0.0.0/8'),     # 127.0.0.0 - 127.255.255.255 (loopback)
      IPAddr.new('169.254.0.0/16'),  # 169.254.0.0 - 169.254.255.255 (link-local)
      IPAddr.new('::1/128'),         # IPv6 loopback
      IPAddr.new('fc00::/7'),        # IPv6 unique local
      IPAddr.new('fe80::/10')        # IPv6 link-local
    ]
    
    private_ranges.any? { |range| range.include?(ip) }
  rescue IPAddr::InvalidAddressError
    # If we can't parse it, assume it's invalid and skip geocoding
    true
  end
  
  def fetch_geocoding_data(ip_address)
    api_key = ENV['GEOCODER_API_KEY']
    return nil unless api_key
    
    url = "https://geocoder.hackclub.com/v1/geoip?ip=#{ip_address}&key=#{api_key}"
    
    require 'net/http'
    require 'json'
    
    uri = URI(url)
    response = Net::HTTP.get_response(uri)
    
    if response.code == '200'
      JSON.parse(response.body)
    else
      Rails.logger.warn "Geocoding API returned #{response.code}: #{response.body}"
      nil
    end
  end
end
