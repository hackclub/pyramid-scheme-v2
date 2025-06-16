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
  scope :ordered, -> { order(:sort_order, :name) }
  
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

  # Sort order management
  def move_up!
    return unless sort_order > 0
    other_campaign = Campaign.where(sort_order: sort_order - 1).first
    if other_campaign
      Campaign.transaction do
        other_campaign.update!(sort_order: sort_order)
        update!(sort_order: sort_order - 1)
      end
    end
  end

  def move_down!
    max_order = Campaign.maximum(:sort_order) || 0
    return unless sort_order < max_order
    other_campaign = Campaign.where(sort_order: sort_order + 1).first
    if other_campaign
      Campaign.transaction do
        other_campaign.update!(sort_order: sort_order)
        update!(sort_order: sort_order + 1)
      end
    end
  end

  def self.reorder_by_ids(campaign_ids)
    Campaign.transaction do
      campaign_ids.each_with_index do |id, index|
        Campaign.find(id).update!(sort_order: index)
      end
    end
  end
  
  private
  
  def generate_slug
    self.slug = name.downcase.gsub(/[^a-z0-9]+/, '-').gsub(/^-|-$/, '')
  end
end
