class ReverseGeocodePosterJob < ApplicationJob
  queue_as :default
  
  def perform(poster_id)
    Rails.logger.info "ReverseGeocodePosterJob started for poster ID: #{poster_id}"
    poster = Poster.find(poster_id)
    
    # Skip if already geocoded
    if poster.address.present? || poster.city.present?
      Rails.logger.info "Poster #{poster.id} already geocoded, skipping"
      return
    end
    
    begin
      result = ReverseGeocodingService.reverse_geocode(poster.latitude, poster.longitude)
      
      poster.update!(
        address: result[:address],
        city: result[:city],
        state: result[:state],
        country: result[:country]
      )
      
      Rails.logger.info "Reverse geocoding completed for poster #{poster.id}: #{result}"
      
    rescue => e
      Rails.logger.error "Failed to reverse geocode poster #{poster.id}: #{e.message}"
      # Don't mark as failed permanently, allow retry
    end
  end
end
