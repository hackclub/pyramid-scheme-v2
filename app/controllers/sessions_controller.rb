class SessionsController < ApplicationController
  skip_before_action :require_login_for_authenticated_routes
  def github
    # This action is no longer needed - we'll use a form that POSTs directly to /auth/github
    redirect_to '/auth/github', allow_other_host: true
  end

  def callback
    auth = request.env['omniauth.auth']
    
    # Find or create user from OAuth data
    user = User.from_omniauth(auth)
    
    # Debug logging
    Rails.logger.info "=== OAuth Callback Debug ==="
    Rails.logger.info "Auth UID: #{auth.uid}"
    Rails.logger.info "Auth username: #{auth.info.nickname}"
    Rails.logger.info "User object: #{user.inspect}"
    Rails.logger.info "User ID: #{user&.id}"
    Rails.logger.info "User persisted?: #{user&.persisted?}"
    Rails.logger.info "User errors: #{user&.errors&.full_messages}"
    
    # Store user ID in session
    session[:user_id] = user.id
    
    Rails.logger.info "Session ID: #{session.id}"
    Rails.logger.info "User ID set: #{session[:user_id]}"
    Rails.logger.info "Request protocol: #{request.protocol}"
    Rails.logger.info "Request SSL?: #{request.ssl?}"
    Rails.logger.info "X-Forwarded-Proto: #{request.headers['X-Forwarded-Proto']}"
    Rails.logger.info "==========================="
    
    # Redirect to birthday form if not provided, otherwise to dashboard
    if user.birthday_provided?
      redirect_to user_dashboard_path, notice: "Successfully logged in as #{user.username}!"
    else
      redirect_to users_birthday_path, notice: "Welcome #{user.username}! Please tell us your birthday to continue."
    end
  end

  def failure
    Rails.logger.error "OAuth failure: #{params[:message]} - #{params[:strategy]}"
    redirect_to root_path, alert: "Authentication failed. Please try again."
  end

  def destroy
    session.clear
    redirect_to root_path, notice: "Successfully logged out!"
  end
end
