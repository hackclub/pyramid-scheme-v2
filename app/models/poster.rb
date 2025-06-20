class Poster < ApplicationRecord
  MINIMUM_DISTANCE_FEET = 5
  
  belongs_to :user
  belongs_to :campaign, optional: true
  belongs_to :poster_template, optional: true
  has_one_attached :image
  
  # Note: qr_id is a text field that matches visit.qr_id, not a foreign key
  # Must match both qr_id AND referral_code since qr_id is only unique per user
  def visits
    return Visit.none unless qr_id.present? && user.present?
    Visit.where(qr_id: qr_id, referral_code: user.referral_code)
  end
  
  validates :latitude, :longitude, presence: true, numericality: true
  validates :status, inclusion: { in: %w[pending approved rejected] }
  validates :image, presence: true
  validate :image_attached
  validate :not_too_close_to_other_posters
  
  before_save :update_location_point
  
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

    source_geom = "ST_Transform(ST_SetSRID('#{location}'::geometry, COALESCE(NULLIF(ST_SRID('#{location}'::geometry), 0), 4326)), 4326)"

    nearest_approved = Poster.approved
                             .where.not(id: id)
                             .order(Arel.sql("ST_Distance(ST_Transform(ST_SetSRID(location, COALESCE(NULLIF(ST_SRID(location), 0), 4326)), 4326), #{source_geom})"))
                             .limit(1)
                             .first

    return nil unless nearest_approved

    target_geom = "ST_Transform(ST_SetSRID('#{nearest_approved.location}'::geometry, COALESCE(NULLIF(ST_SRID('#{nearest_approved.location}'::geometry), 0), 4326)), 4326)"
    distance_in_meters = ActiveRecord::Base.connection.select_value(
      "SELECT ST_Distance(#{source_geom}::geography, #{target_geom}::geography)"
    )

    return nil unless distance_in_meters

    (distance_in_meters * 3.28084).round(1)
  end

  private
  
  def update_location_point
    if latitude.present? && longitude.present?
      self.location = "SRID=4326;POINT(#{longitude} #{latitude})"
    end
  end

  def image_attached
    errors.add(:image, "must be attached") unless image.attached?
  end

  def not_too_close_to_other_posters
    return unless latitude.present? && longitude.present? && pending?
  
    temp_location_for_check = "SRID=4326;POINT(#{longitude} #{latitude})"
    distance_meters = MINIMUM_DISTANCE_FEET * 0.3048
  
    closest_poster = Poster.where.not(id: id)
                           .where(status: ['approved', 'pending'])
                           .order(Arel.sql("ST_Distance(ST_Transform(ST_SetSRID(location, COALESCE(NULLIF(ST_SRID(location), 0), 4326)), 4326), ST_GeomFromText('#{temp_location_for_check}', 4326))"))
                           .limit(1)
                           .first
  
    return unless closest_poster
  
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
