class ProcessPosterJob < ApplicationJob
  queue_as :default

  def perform(poster)
    return unless poster.is_a?(Poster)
    
    # Process the poster image if needed
    process_image(poster) if poster.image.attached?
    
    # Award ticket to user (immediate reward for posting)
    award_poster_ticket(poster)
    
    # You could add additional processing here like:
    # - Image analysis/validation
    # - Location verification
    # - Auto-approval based on criteria
    
    Rails.logger.info "Processed poster #{poster.id} for user #{poster.user.username}"
  end
  
  private
  
  def process_image(poster)
    # Ensure the image is properly attached and accessible
    return unless poster.image.attached?
    
    # You could add image processing here:
    # - Resize images
    # - Generate thumbnails
    # - Run content moderation
    # - Extract EXIF data for additional verification
    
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
