class ReferringDomainsController < ApplicationController
  skip_before_action :handle_referring_domain
  skip_before_action :require_login_for_authenticated_routes

  before_action :find_campaign_by_domain
  before_action :redirect_if_no_campaign

  def index
    # Redirect root domain visits to campaign redirect URL
    redirect_url = @detected_campaign&.redirect_url
    if redirect_url
      redirect_to redirect_url, allow_other_host: true, status: :found
    else
      redirect_to main_site_url, allow_other_host: true
    end
  end

  def show
    @referral_code = params[:referral_code]
    @referrer = User.find_by(referral_code: @referral_code)
    
    if @referrer.nil?
      Rails.logger.warn "Invalid referral code accessed: '#{@referral_code}' from #{request.remote_ip} via #{request.user_agent}"
      redirect_to main_site_url, alert: "Invalid referral code.", allow_other_host: true
      return
    end

    # Log the visit
    log_visit(@referral_code, @detected_campaign)
    
    # Redirect to campaign URL
    redirect_url = determine_redirect_url(@detected_campaign)
    redirect_to redirect_url, allow_other_host: true, status: :found
  end

  private

  def find_campaign_by_domain
    @detected_campaign = Campaign.find_by_referring_domain(request.host)
  end

  def redirect_if_no_campaign
    unless @detected_campaign
      Rails.logger.warn "Unknown referring domain accessed: '#{request.host}' from #{request.remote_ip}"
      redirect_to main_site_url, allow_other_host: true
    end
  end

  def determine_redirect_url(campaign)
    base_url = campaign&.redirect_url
    return main_site_url unless base_url
    
    "#{base_url}?ref=#{@referral_code}"
  end

  def log_visit(referral_code, campaign)
    # Detect source: QR code vs link click
    qr_param = params[:qr]
    source = qr_param.present? ? 'qr_code' : 'link'
    
    # Extract QR ID from parameter
    qr_id = qr_param.present? && qr_param != '1' ? qr_param : nil
    
    # Get referring URL from the request
    referring_url = request.referer
    
    # Create visit record synchronously for referring domains
    # (we can be more direct here since this is a simpler flow)
    visit = Visit.new(
      referral_code: referral_code,
      user: @referrer,
      ip_address: request.remote_ip,
      user_agent: request.user_agent,
      source: source,
      referring_url: referring_url,
      qr_id: qr_id,
      campaign: campaign
    )
    
    visit.save
  rescue => e
    # Log error but don't fail the redirect
    Rails.logger.error "Failed to create visit: #{e.message}"
  end

  def main_site_url
    # This should be the main pyramid scheme site URL
    ENV['MAIN_SITE_URL'] || 'https://hackclub.win'
  end
end
