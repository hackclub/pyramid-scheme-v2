class Campaign < ApplicationRecord
  include ReferralUrlGenerator
  
  has_many :poster_templates, dependent: :destroy
  has_many :posters, dependent: :nullify
  has_many :ticket_transactions, dependent: :nullify
  has_many :prizes, dependent: :nullify
  has_many :visits, dependent: :nullify
  has_many :referred_sign_ups, dependent: :destroy
  
  validates :name, presence: true
  validates :slug, presence: true, uniqueness: true, format: { with: /\A[a-z0-9-]+\z/ }
  validates :redirect_url, presence: true, format: { with: URI::DEFAULT_PARSER.make_regexp(%w[http https]) }
  validates :referring_domain, uniqueness: { allow_blank: true }, format: { 
    with: /\A(?:[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\.)*[a-zA-Z0-9](?:[a-zA-Z0-9-]{0,61}[a-zA-Z0-9])?\z/,
    message: 'is not a valid domain name',
    allow_blank: true
  }
  
  scope :active, -> { where(active: true) }
  scope :current, -> { where('(start_date IS NULL OR start_date <= ?) AND (end_date IS NULL OR end_date >= ?)', Date.current, Date.current) }
  
  before_validation :generate_slug, if: -> { slug.blank? && name.present? }
  
  def active_and_current?
    active? && (start_date.nil? || start_date <= Date.current) && (end_date.nil? || end_date >= Date.current)
  end
  
  def to_param
    slug
  end
  
  # Generate referral URL to this app for a user
  def referral_url_for_user(user)
    referral_url_for(user, self)
  end
  
  # Generate the redirect URL (where the referral actually goes)
  def redirect_url_for_user(user)
    campaign_redirect_url_for(user, self)
  end

  # Find campaign by referring domain
  def self.find_by_referring_domain(domain)
    return nil if domain.blank?
    find_by(referring_domain: domain)
  end

  # Check if campaign has a referring domain configured
  def has_referring_domain?
    referring_domain.present?
  end
  
  private
  
  def generate_slug
    self.slug = name.downcase.gsub(/[^a-z0-9]+/, '-').gsub(/^-|-$/, '')
  end
end
