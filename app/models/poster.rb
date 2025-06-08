class Poster < ApplicationRecord
  belongs_to :user
  belongs_to :campaign, optional: true
  belongs_to :poster_template, optional: true
  has_one_attached :image
  has_many :visits, dependent: :nullify
  
  validates :latitude, :longitude, presence: true, numericality: true
  validates :status, inclusion: { in: %w[pending approved rejected] }
  validates :image, presence: true
  validate :not_too_close_to_approved_posters
  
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
  
  # Update PostGIS location column when lat/lng changes
  before_save :update_location_point
  
  # Calculate distance between this poster and another poster in feet using PostGIS
  def distance_to(other_poster)
    return 0 if self == other_poster || location.nil? || other_poster.location.nil?
    
    # Use PostGIS ST_Distance to get distance in meters, convert to feet
    sql = sanitize_sql_for_conditions([
      "SELECT ST_Distance(posters1.location, posters2.location) FROM posters posters1, posters posters2 WHERE posters1.id = ? AND posters2.id = ?",
      id, other_poster.id
    ])
    
    meters = self.class.connection.select_value(sql)
    
    return 0 if meters.nil?
    
    # Convert meters to feet (1 meter = 3.28084 feet)
    meters.to_f * 3.28084
  end
  
  # Find all posters within a certain distance (in feet) using PostGIS
  def nearby_posters(distance_feet = 25)
    return Poster.none if location.nil?
    
    # Convert feet to meters for PostGIS (1 foot = 0.3048 meters)
    distance_meters = distance_feet * 0.3048
    
    Poster.where.not(id: id)
          .where("ST_DWithin(location, ?, ?)", location, distance_meters)
  end
  
  # Find approved posters within 25 feet
  def nearby_approved_posters(distance_feet = 25)
    nearby_posters(distance_feet).approved
  end
  
  # Find pending posters within 25 feet
  def nearby_pending_posters(distance_feet = 25)
    nearby_posters(distance_feet).pending
  end
  
  # Check if this poster is too close to any approved posters
  def too_close_to_approved_posters?
    nearby_approved_posters.exists?
  end
  
  private
  
  # Update the PostGIS location point when latitude/longitude changes
  def update_location_point
    if latitude.present? && longitude.present?
      self.location = "SRID=4326;POINT(#{longitude} #{latitude})"
    end
  end
  
  def not_too_close_to_approved_posters
    return unless latitude.present? && longitude.present?
    
    # Only validate proximity for pending posters
    return unless pending?
    
    # Temporarily set location for validation
    temp_location = "SRID=4326;POINT(#{longitude} #{latitude})"
    original_location = location
    self.location = temp_location
    
    # Check for approved posters within 25 feet
    if too_close_to_approved_posters?
      nearest = nearby_approved_posters.first
      distance = distance_to(nearest).round(1)
      errors.add(:base, "Cannot place poster within 25 feet of an existing approved poster. There is an approved poster #{distance} feet away.")
    end
    
    # Restore original location
    self.location = original_location
  end
end
