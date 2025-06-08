class PosterTemplate < ApplicationRecord
  belongs_to :campaign
  has_one_attached :pdf
  has_many :posters, dependent: :nullify
  
  validates :qr_x, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :qr_y, presence: true, numericality: { greater_than_or_equal_to: 0 }
  validates :qr_width, presence: true, numericality: { greater_than: 0 }
  validates :pdf, presence: true
  validate :pdf_must_be_pdf
  
  scope :active, -> { where(active: true) }
  scope :for_campaign, ->(campaign) { where(campaign: campaign) }
  
  def pdf_variants
    {
      thumbnail: pdf.representation(resize_to_fill: [150, 150]),
      preview: pdf.representation(resize_to_fill: [400, 300]),
      large: pdf.representation(resize_to_fill: [800, 600])
    }
  end
  
  def qr_position
    { x: qr_x, y: qr_y, width: qr_width }
  end
  
  def filename
    pdf.filename.to_s
  end
  
  def update_filename(new_filename)
    pdf.blob.update!(filename: new_filename)
  end
  
  private
  
  def pdf_must_be_pdf
    return unless pdf.attached?
    
    unless pdf.content_type == 'application/pdf'
      errors.add(:pdf, 'must be a PDF file')
    end
  end
end
