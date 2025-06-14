module ReferralUrlGenerator
  extend ActiveSupport::Concern
  
  module ClassMethods
    def base_referral_url
      ENV['BASE_REFERRAL_URL'] || Rails.application.routes.default_url_options[:host] || 'http://localhost:3000'
    end
  end
  
  # Generate a referral URL for a user and a specific campaign.
  # @param user [User] The user whose referral code to use.
  # @param campaign [Campaign] The campaign to link to.
  # @return [String] The full referral URL, e.g., "http://localhost:3000/som/refcode"
  def referral_url_for(user, campaign)
    raise ArgumentError, "A campaign must be provided to generate a referral URL." unless campaign.is_a?(Campaign)
    
    # Use campaign's referring domain if available, otherwise use base URL
    base_url = if campaign.has_referring_domain?
                 "https://#{campaign.referring_domain}"
               else
                 self.class.base_referral_url
               end
    
    # New, correct campaign-specific URL: /campaign-slug/referral-code
    "#{base_url}/#{campaign.slug}/#{user.referral_code}"
  end
  
  # Generate the external URL that the referral redirects to (campaign's target)
  def campaign_redirect_url_for(user, campaign)
    return nil unless campaign&.redirect_url
    
    uri = URI.parse(campaign.redirect_url)
    params = URI.decode_www_form(uri.query || '')
    params << ['ref', user.referral_code]
    uri.query = URI.encode_www_form(params)
    uri.to_s
  end
end
