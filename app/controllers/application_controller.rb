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
        # Root path on referring domain - show campaign landing page
        redirect_to action: 'index', controller: 'referring_domains'
        return
      when /^\/([a-z0-9]+)$/
        # Referral code path on referring domain - handle referral
        referral_code = $1
        redirect_to action: 'show', controller: 'referring_domains', referral_code: referral_code
        return
      end
    end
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
