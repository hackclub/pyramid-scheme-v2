class Poster < ApplicationRecord
  belongs_to :user
  has_one_attached :image
  
  validates :latitude, :longitude, presence: true, numericality: true
  validates :status, inclusion: { in: %w[pending approved rejected] }
  validates :image, presence: true
  
  scope :pending, -> { where(status: 'pending') }
  scope :approved, -> { where(status: 'approved') }
  scope :rejected, -> { where(status: 'rejected') }
  
  def location_display
    "Indoor poster photo"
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
end
