class ReferralsController < ApplicationController
  include ApplicationHelper
  skip_before_action :require_login_for_authenticated_routes
  def show
    @referral_code = params[:referral_code]
    @referrer = User.find_by(referral_code: @referral_code)
    
    if @referrer.nil?
      Rails.logger.warn "Invalid referral code accessed: '#{@referral_code}' from #{request.remote_ip} via #{request.user_agent}"
      redirect_to root_path, alert: "Invalid referral code."
      return
    end
    
    # Log the scan
    log_scan(@referral_code)
    
    # Redirect to event URL with ref parameter
    event_redirect_url = "#{event_url}?ref=#{@referral_code}"
    redirect_to event_redirect_url, allow_other_host: true, status: :found
  end
  
  private
  
  def log_scan(referral_code)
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
      poster_id
    )
  rescue => e
    # Log error but don't fail the redirect
    Rails.logger.error "Failed to enqueue visit creation: #{e.message}"
  end
end
