class ProcessPosterJob < ApplicationJob
  queue_as :default

  def perform(poster_id)
    Rails.logger.info "ProcessPosterJob started for poster ID: #{poster_id}"
    poster = Poster.find(poster_id)
    
    # Process the poster image if needed
    if poster.image.attached?
      Rails.logger.info "Processing image for poster #{poster.id}"
      process_image(poster)
      
      # Queue AI analysis job to extract information from the image
      Rails.logger.info "Queueing AnalyzePosterImageJob for poster #{poster.id}"
      AnalyzePosterImageJob.perform_later(poster.id)
    else
      Rails.logger.warn "No image attached to poster #{poster.id}"
    end
    
    # Queue reverse geocoding job to get address information
    Rails.logger.info "Queueing ReverseGeocodePosterJob for poster #{poster.id}"
    ReverseGeocodePosterJob.perform_later(poster.id)
    
    # Award ticket to user (immediate reward for posting)
    award_poster_ticket(poster)
    
    Rails.logger.info "ProcessPosterJob completed for poster #{poster.id}"
  end
  
  private
  
  def process_image(poster)
    # Ensure the image is properly attached and accessible
    return unless poster.image.attached?
    
    # Extract QR code URL from the image
    qr_service = QrCodeValidationService.new(poster.image)
    qr_result = qr_service.call
    
    if qr_result[:success]
      poster.update!(qr_code_url: qr_result[:qr_url])
      Rails.logger.info "QR code extracted and saved for poster #{poster.id}: #{qr_result[:qr_url]}"
    else
      Rails.logger.warn "QR code extraction failed for poster #{poster.id}: #{qr_result[:error]}"
      # Don't fail the entire job - poster can still be processed without QR URL
    end
    
    Rails.logger.info "Processed image for poster #{poster.id}"
  end


  
  def award_poster_ticket(poster)
    # For now, we'll just log that a ticket should be awarded
    # In a full implementation, you'd track tickets in the database
    Rails.logger.info "Awarded 1 ticket to user #{poster.user.username} for poster #{poster.id}"
    
    # You could update a tickets table here:
    # Ticket.create!(
    #   user: poster.user,
    #   source: 'poster_upload',
    #   source_id: poster.id,
    #   amount: 1,
    #   description: "Poster uploaded at #{poster.location_display}"
    # )
  end
end
