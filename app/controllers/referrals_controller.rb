class ReferralsController < ApplicationController
  include ApplicationHelper
  skip_before_action :require_login_for_authenticated_routes

  def show
    @referral_code = params[:referral_code]
    @campaign_slug = params[:campaign_slug]
    @referrer = User.find_by(referral_code: @referral_code)
    
    if @referrer.nil?
      Rails.logger.warn "Invalid referral code accessed: '#{@referral_code}' from #{request.remote_ip} via #{request.user_agent}"
      redirect_to root_path, alert: "Invalid referral code."
      return
    end
    
    # Determine campaign from the URL slug
    campaign = determine_campaign
    
    if campaign.nil?
      Rails.logger.warn "Invalid campaign slug accessed: '#{@campaign_slug}' from #{request.remote_ip}"
      redirect_to root_path, alert: "Invalid campaign."
      return
    end

    poster = determine_poster
    
    # Log the scan with campaign info
    log_scan(@referral_code, campaign, poster)
    
    # Redirect to campaign-specific URL
    redirect_url = determine_redirect_url(campaign)
    redirect_to redirect_url, allow_other_host: true, status: :found
  end
  
  private
  
  def determine_campaign
    # The campaign is now determined solely by the slug in the URL path.
    Campaign.find_by(slug: @campaign_slug)
  end
  
  def determine_poster
    # Extract poster ID from QR parameter
    qr_param = params[:qr]
    return nil unless qr_param.present? && qr_param != '1'
    
    # Find poster by poster_id
    Poster.find_by(poster_id: qr_param)
  end
  
  def determine_redirect_url(campaign)
    base_url = campaign&.redirect_url || event_url
    "#{base_url}?ref=#{@referral_code}"
  end
  
  def log_scan(referral_code, campaign, poster = nil)
    # Detect source: QR code vs link click
    qr_param = params[:qr]
    source = qr_param.present? ? 'qr_code' : 'link'
    
    # Extract poster ID from QR parameter if it's not just '1'
    poster_id = nil
    if qr_param.present? && qr_param != '1'
      poster_id = qr_param
    end
    
    # Get referring URL from the request
    referring_url = request.referer
    
    # Enqueue job to create visit with geocoding - don't block the redirect
    CreateVisitJob.perform_later(
      referral_code,
      request.remote_ip,
      request.user_agent,
      source,
      referring_url,
      poster_id,
      campaign&.id
    )
  rescue => e
    # Log error but don't fail the redirect
    Rails.logger.error "Failed to enqueue visit creation: #{e.message}"
  end
end
