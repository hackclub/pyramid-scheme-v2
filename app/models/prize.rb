class Prize < ApplicationRecord
  has_one_attached :image
  
  validates :name, presence: true
  validates :cost, presence: true, numericality: { greater_than: 0 }
  validates :position, presence: true, numericality: { greater_than: 0 }
  validates :emoji, presence: true
  
  scope :active, -> { where(active: true) }
  scope :ordered_by_position, -> { order(:position) }
  scope :ordered_by_cost, -> { order(:cost) }
  
  before_validation :set_default_position, on: :create
  before_validation :set_default_active, on: :create
  
  def image_variants
    {
      thumbnail: image.variant(resize_to_fill: [150, 150]),
      card: image.variant(resize_to_fill: [400, 300]),
      large: image.variant(resize_to_fill: [800, 600])
    }
  end
  
  private
  
  def set_default_position
    self.position ||= (Prize.maximum(:position) || 0) + 1
  end
  
  def set_default_active
    self.active = true if active.nil?
  end
end
