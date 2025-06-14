class ApplicationController < ActionController::Base
  # Only allow modern browsers supporting webp images, web push, badges, import maps, CSS nesting, and CSS :has.
  allow_browser versions: :modern
  
  before_action :handle_referring_domain
  before_action :require_login_for_authenticated_routes
  
  # Session management helpers
  def current_user
    @current_user ||= User.find(session[:user_id]) if session[:user_id]
  rescue ActiveRecord::RecordNotFound
    # Handle case where user_id in session doesn't exist in database
    session[:user_id] = nil
    nil
  end
  
  def logged_in?
    !!current_user
  end
  
  def require_login
    unless logged_in?
      redirect_to root_path, alert: "Please log in to access this page."
    end
  end
  
  def admin_user?
    logged_in? && current_user.admin?
  end
  
  def require_admin
    unless admin_user?
      redirect_to root_path, alert: "Access denied. Admin privileges required."
    end
  end
  
  helper_method :current_user, :logged_in?, :admin_user?
  
  private
  
  def handle_referring_domain
    # Check if current domain matches any campaign's referring domain
    referring_campaign = Campaign.find_by_referring_domain(request.host)
    
    if referring_campaign
      # This request is coming from a referring domain
      case request.path
      when '/'
        # Root path on referring domain - redirect to campaign URL
        redirect_url = referring_campaign.redirect_url
        if redirect_url
          redirect_to redirect_url, allow_other_host: true, status: :found
        else
          redirect_to ENV['MAIN_SITE_URL'] || 'https://hackclub.win', allow_other_host: true
        end
        return
      when /^\/([a-z0-9]+)$/
        # Referral code path on referring domain - handle referral directly
        referral_code = $1
        referrer = User.find_by(referral_code: referral_code)
        
        if referrer.nil?
          Rails.logger.warn "Invalid referral code accessed: '#{referral_code}' from #{request.remote_ip} via #{request.user_agent}"
          redirect_to ENV['MAIN_SITE_URL'] || 'https://hackclub.win', alert: "Invalid referral code.", allow_other_host: true
          return
        end

        # Log the visit
        log_referring_domain_visit(referral_code, referring_campaign, referrer)
        
        # Redirect to campaign URL with ref parameter
        redirect_url = "#{referring_campaign.redirect_url}?ref=#{referral_code}"
        redirect_to redirect_url, allow_other_host: true, status: :found
        return
      end
    end
  end

  def log_referring_domain_visit(referral_code, campaign, referrer)
    # Detect source: QR code vs link click
    qr_param = params[:qr]
    source = qr_param.present? ? 'qr_code' : 'link'
    
    # Extract QR ID from parameter
    qr_id = qr_param.present? && qr_param != '1' ? qr_param : nil
    
    # Get referring URL from the request
    referring_url = request.referer
    
    # Create visit record synchronously for referring domains
    visit = Visit.new(
      referral_code: referral_code,
      user: referrer,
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
   
  def require_login_for_authenticated_routes
    # New check for dynamic campaign referral paths
    is_referral_path = request.path.match?(/^\/[a-z0-9-]+\/[a-z0-9]+$/)
    
    # Skip authentication for public and referral routes
    if public_routes.include?(request.path) || 
       request.path.start_with?('/auth/') ||
       authenticated_routes_to_skip.any? { |route| request.path.start_with?(route) } ||
       is_referral_path
      Rails.logger.info "Skipping auth for #{request.path}"
      return
    end
    
    Rails.logger.info "Requiring auth for #{request.path}, logged_in?: #{logged_in?}"
    require_login
  end
  
  def public_routes
    [
      '/',
      '/login',
      '/logout',
      '/up',
      '/home/visit_data'
    ]
  end
  
  def authenticated_routes_to_skip
    [
      '/jobs'  # Mission Control Jobs - handled by AdminController
    ]
  end
end
