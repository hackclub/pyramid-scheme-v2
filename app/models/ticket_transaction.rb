class TicketTransaction < ApplicationRecord
  belongs_to :user
  belongs_to :approved_by, class_name: 'User', optional: true
  belongs_to :campaign, optional: true
  
  enum :status, { 
    pending: 'pending', 
    approved: 'approved', 
    rejected: 'rejected' 
  }
  
  enum :transaction_type, { 
    poster: 'poster',
    sign_up: 'sign_up', 
    project_ship: 'project_ship',
    manual_adjustment: 'manual_adjustment'
  }
  
  validates :amount, presence: true, numericality: true
  validates :description, presence: true
  validates :status, presence: true
  validates :transaction_type, presence: true
  
  scope :approved, -> { where(status: 'approved') }
  scope :pending, -> { where(status: 'pending') }
end
