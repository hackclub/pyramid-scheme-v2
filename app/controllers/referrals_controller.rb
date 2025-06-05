class ReferralsController < ApplicationController
  include ApplicationHelper
  def show
    @referral_code = params[:referral_code]
    @referrer = User.find_by(referral_code: @referral_code)
    
    if @referrer.nil?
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
    ip_address = request.remote_ip
    
    # Debounce: only log one scan per second per IP address
    recent_scan = Scan.where(ip_address: ip_address)
                     .where('created_at > ?', 1.second.ago)
                     .exists?
    
    return if recent_scan
    
    Scan.create!(
      referral_code: referral_code,
      ip_address: ip_address,
      user_agent: request.user_agent
    )
  rescue => e
    # Log error but don't fail the redirect
    Rails.logger.error "Failed to log scan: #{e.message}"
  end
end
