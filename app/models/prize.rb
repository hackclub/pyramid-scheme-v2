class Prize < ApplicationRecord
  has_one_attached :image
  belongs_to :campaign, optional: true
  
  validates :name, presence: true
  validates :cost, presence: true, numericality: { greater_than: 0 }
  validates :position, presence: true, numericality: { greater_than: 0 }
  validates :emoji, presence: true
  
  scope :active, -> { where(active: true) }
  scope :ordered_by_position, -> { order(:position) }
  scope :ordered_by_cost, -> { order(:cost) }
  
  before_validation :set_default_position, on: :create
  before_validation :set_default_active, on: :create
  
  after_save :clear_prize_caches
  after_destroy :clear_prize_caches
  
  def image_variants
    return {} unless image.attached?
    
    {
      thumbnail: image.variant(resize_to_fill: [150, 150], format: :webp),
      card: image.variant(resize_to_fill: [400, 300], format: :webp),
      large: image.variant(resize_to_fill: [1200, 900], format: :webp)
    }
  end
  
  private
  
  def set_default_position
    self.position ||= (Prize.maximum(:position) || 0) + 1
  end
  
  def set_default_active
    self.active = true if active.nil?
  end
  
  def clear_prize_caches
    Rails.cache.delete("active_prizes_by_cost")
    Rails.cache.delete("active_prizes_display")
    Rails.cache.delete("featured_prizes_homepage")
  end
end
