class CreateVisitJob < ApplicationJob
  queue_as :default

  def perform(referral_code, ip_address, user_agent, source = 'link', referring_url = nil, poster_id = nil, campaign_id = nil)
    # Skip if this looks like a duplicate (debouncing)
    recent_visit = Visit.where(ip_address: ip_address)
                        .where('created_at > ?', 1.second.ago)
                        .exists?
    
    return if recent_visit

    # Create visit with geocoding data if it's a public IP
    visit_attributes = {
      referral_code: referral_code,
      ip_address: ip_address,
      user_agent: user_agent,
      source: source,
      referring_url: referring_url,
      campaign_id: campaign_id
    }

    # Link to poster if poster_id is provided
    if poster_id.present?
      poster = Poster.joins(:user)
                    .where(users: { referral_code: referral_code })
                    .where(poster_id: poster_id)
                    .first
      
      if poster
        visit_attributes[:poster_id] = poster.id
        Rails.logger.info "Linked visit to poster #{poster.id} (poster_id: #{poster_id})"
      else
        Rails.logger.warn "No poster found for referral_code: #{referral_code}, poster_id: #{poster_id}"
      end
    end

    # Add geocoding data for public IPs
    unless private_ip?(ip_address)
      geocoding_data = fetch_geocoding_data(ip_address)
      if geocoding_data
        visit_attributes.merge!(
          latitude: geocoding_data['lat'],
          longitude: geocoding_data['lng'],
          city: geocoding_data['city'],
          region: geocoding_data['region'],
          country_name: geocoding_data['country_name'],
          country_code: geocoding_data['country_code'],
          postal_code: geocoding_data['postal_code'],
          timezone: geocoding_data['timezone'],
          org: geocoding_data['org'],
          geocoded_at: Time.current
        )
      end
    else
      # Mark private IPs as geocoded but with no location data
      visit_attributes[:geocoded_at] = Time.current
    end

    # Create the visit with all data at once
    visit = Visit.create!(visit_attributes)
    
    Rails.logger.info "Created visit #{visit.id} for referral #{referral_code} from #{ip_address} via #{source}"
    
  rescue => e
    Rails.logger.error "Failed to create visit: #{e.message}"
    Rails.logger.error e.backtrace.join("\n")
    # Don't re-raise - we don't want to break the user's redirect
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
      data = JSON.parse(response.body)
      Rails.logger.info "Successfully geocoded #{ip_address}: #{data['city']}, #{data['country_name']}"
      data
    else
      Rails.logger.warn "Geocoding API returned #{response.code}: #{response.body}"
      nil
    end
  rescue => e
    Rails.logger.error "Error geocoding #{ip_address}: #{e.message}"
    nil
  end
end
