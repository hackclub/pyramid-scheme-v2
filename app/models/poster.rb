class Poster < ApplicationRecord
  # Minimum distance required between posters (in feet)
  MINIMUM_DISTANCE_FEET = 5
  
  belongs_to :user
  belongs_to :campaign, optional: true
  belongs_to :poster_template, optional: true
  has_one_attached :image
  has_many :visits, dependent: :nullify
  
  validates :latitude, :longitude, presence: true, numericality: true
  validates :status, inclusion: { in: %w[pending approved rejected] }
  validates :image, presence: true
  validates :qr_code_url, presence: true, format: { with: URI::DEFAULT_PARSER.make_regexp, message: "must be a valid URL" }
  validate :not_too_close_to_other_posters
  validate :validate_qr_code_in_image
  
  scope :pending, -> { where(status: 'pending') }
  scope :approved, -> { where(status: 'approved') }
  scope :rejected, -> { where(status: 'rejected') }
  
  def location_display
    if city.present? && state.present?
      "#{city}, #{state}"
    elsif city.present?
      city
    elsif address.present?
      address
    else
      "#{latitude.round(4)}, #{longitude.round(4)}"
    end
  end
  
  def full_address
    components = [address, city, state, country].compact
    components.join(', ').presence || "#{latitude.round(6)}, #{longitude.round(6)}"
  end
  
  def approve!
    update!(status: 'approved')
  end
  
  def reject!
    update!(status: 'rejected')
  end
  
  def pending?
    status == 'pending'
  end
  
  def approved?
    status == 'approved'
  end
  
  def rejected?
    status == 'rejected'
  end
  
  # Image variants for different display contexts
  def image_variants
    return {} unless image.attached?
    
    {
      thumbnail: image.variant(resize_to_fill: [150, 150], format: :webp),
      small: image.variant(resize_to_fill: [300, 200], format: :webp),
      medium: image.variant(resize_to_limit: [400, 400], format: :webp),
      large: image.variant(resize_to_limit: [1200, 900], format: :webp)
    }
  end

  # Set raw image data for QR code processing (before upload to storage)
  def set_raw_image_data(data)
    @raw_image_data = data
  end
  
  # Update PostGIS location column when lat/lng changes
  before_save :update_location_point
  # Extract QR code URL from image before validation
  before_validation :extract_qr_code_url, if: :image_attached_and_changed?
  
  # Find all posters (approved or pending) within a certain distance
  def nearby_posters(distance_feet = MINIMUM_DISTANCE_FEET)
    return Poster.none if location.nil?
    distance_meters = distance_feet * 0.3048
    Poster.where.not(id: id)
          .where(status: ['approved', 'pending'])
          .where("ST_DWithin(ST_Transform(ST_SetSRID(location, COALESCE(NULLIF(ST_SRID(location), 0), 4326)), 4326)::geography, ST_Transform(ST_SetSRID(?::geometry, COALESCE(NULLIF(ST_SRID(?::geometry), 0), 4326)), 4326)::geography, ?)", location, location, distance_meters)
  end
  
  # Calculate distance to nearest approved poster in feet
  def distance_to_nearest_approved_poster
    return nil if location.nil?
    
    # Ensure we're working with 4326 SRID
    source_geom = "ST_Transform(ST_SetSRID('#{location}'::geometry, COALESCE(NULLIF(ST_SRID('#{location}'::geometry), 0), 4326)), 4326)"
    
    nearest_approved = Poster.approved
                             .where.not(id: id)
                             .order(Arel.sql("ST_Distance(ST_Transform(ST_SetSRID(location, COALESCE(NULLIF(ST_SRID(location), 0), 4326)), 4326), #{source_geom})"))
                             .limit(1)
                             .first
    
    return nil unless nearest_approved
    
    # Calculate distance using PostGIS geography
    target_geom = "ST_Transform(ST_SetSRID('#{nearest_approved.location}'::geometry, COALESCE(NULLIF(ST_SRID('#{nearest_approved.location}'::geometry), 0), 4326)), 4326)"
    distance_in_meters = ActiveRecord::Base.connection.select_value(
      "SELECT ST_Distance(#{source_geom}::geography, #{target_geom}::geography)"
    )
    
    return nil unless distance_in_meters
    
    # Convert meters to feet
    (distance_in_meters * 3.28084).round(1)
  end
  
  private
  
  # Update the PostGIS location point when latitude/longitude changes
  def update_location_point
    if latitude.present? && longitude.present?
      self.location = "SRID=4326;POINT(#{longitude} #{latitude})"
    end
  end
  
  # Check if image is attached and has changed
  def image_attached_and_changed?
    image.attached? && (new_record? || image.changed?)
  end
  
  # Extract QR code URL from the attached image
  def extract_qr_code_url
    return unless image.attached?
    
    Rails.logger.info "Extracting QR code from image..."
    
    begin
      # Use raw file data if available, otherwise fall back to ActiveStorage
      image_source = @raw_image_data || image
      qr_service = QrCodeValidationService.new(image_source)
      qr_result = qr_service.call
      
      if qr_result[:success]
        self.qr_code_url = qr_result[:qr_url]
        Rails.logger.info "QR code extracted successfully: #{qr_result[:qr_url]}"
      else
        Rails.logger.error "QR code extraction failed: #{qr_result[:error]}"
        # Don't set qr_code_url if extraction failed - let validation handle the error
      end
    rescue => e
      Rails.logger.error "QR code extraction error: #{e.message}"
      # Don't set qr_code_url if extraction failed - let validation handle the error
    end
  end
  
  # Validate that a QR code is present in the image
  def validate_qr_code_in_image
    return unless image.attached?
    return if qr_code_url.present? # Skip if QR code URL was already extracted successfully
    
    Rails.logger.info "Validating QR code in image..."
    
    begin
      # Use raw file data if available, otherwise fall back to ActiveStorage
      image_source = @raw_image_data || image
      qr_service = QrCodeValidationService.new(image_source)
      qr_result = qr_service.call
      
      unless qr_result[:success]
        errors.add(:image, "must contain a valid QR code. #{qr_result[:error]}")
      end
    rescue => e
      Rails.logger.error "QR code validation error: #{e.message}"
      errors.add(:image, "could not be processed for QR code validation: #{e.message}")
    end
  end
  
  def not_too_close_to_other_posters
    return unless latitude.present? && longitude.present? && pending?
  
    # This check is crucial for the API, as `self.location` might not be set yet on a new record
    temp_location_for_check = "SRID=4326;POINT(#{longitude} #{latitude})"
    
    distance_meters = MINIMUM_DISTANCE_FEET * 0.3048
  
    # Find the closest poster using a single, efficient query
    closest_poster = Poster.where.not(id: id)
                           .where(status: ['approved', 'pending'])
                           .order(Arel.sql("ST_Distance(ST_Transform(ST_SetSRID(location, COALESCE(NULLIF(ST_SRID(location), 0), 4326)), 4326), ST_GeomFromText('#{temp_location_for_check}', 4326))"))
                           .limit(1)
                           .first
  
    return unless closest_poster
  
    # Calculate distance to the closest poster
    target_geom = "ST_Transform(ST_SetSRID('#{closest_poster.location}'::geometry, COALESCE(NULLIF(ST_SRID('#{closest_poster.location}'::geometry), 0), 4326)), 4326)"
    distance_in_meters = ActiveRecord::Base.connection.select_value(
      "SELECT ST_Distance(ST_GeomFromText('#{temp_location_for_check}', 4326)::geography, #{target_geom}::geography)"
    )
  
    if distance_in_meters && distance_in_meters < distance_meters
      distance_feet = (distance_in_meters * 3.28084).round(1)
      errors.add(:base, "Poster is too close to another. It's #{distance_feet} feet away, but must be at least #{MINIMUM_DISTANCE_FEET} feet.", type: :location_too_close)
    end
  end
end
