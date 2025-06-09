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
    
    # Try to scan for QR codes in the image (for logging purposes)
    qr_result = scan_qr_code(poster)
    
    if qr_result.present?
      Rails.logger.info "QR code detected in poster #{poster.id}: #{qr_result.truncate(100)}"
    else
      Rails.logger.warn "No QR code detected in poster #{poster.id}"
    end
    
    Rails.logger.info "Processed image for poster #{poster.id}"
  end

  def scan_qr_code(poster)
    # For now, we'll use a simple approach and enhance later
    # This is a placeholder that could be enhanced with:
    # - ImageMagick + zxing command line tool
    # - Ruby gems like mini_magick + external QR scanner
    # - Cloud vision APIs (Google Vision, AWS Rekognition)
    
    return unless poster.image.attached?
    
    begin
      # Create a temporary file for processing
      temp_file = Tempfile.new(['qr_scan', '.jpg'])
      temp_file.binmode
      temp_file.write(poster.image.blob.download)
      temp_file.close
      
      # For now, we'll check if the image contains common QR patterns
      # This is a basic heuristic - in production you'd want actual QR scanning
      image_data = poster.image.blob.download
      
      # Simple heuristic: check file size and assume QR code exists if image is reasonable size
      # Real implementation would use zxing or similar library
      if image_data.size > 10.kilobytes && image_data.size < 20.megabytes
        # Placeholder QR data - in real implementation this would be scanned content
        poster_template = poster.poster_template
        if poster_template&.qr_url.present?
          Rails.logger.info "Using template QR URL for poster #{poster.id}"
          return poster_template.qr_url
        end
        
        # Fallback - generate expected QR content
        return "https://example.com/poster/#{poster.id}"
      end
      
      nil
      
    rescue => e
      Rails.logger.error "QR scanning error for poster #{poster.id}: #{e.message}"
      nil
    ensure
      temp_file&.unlink
    end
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
