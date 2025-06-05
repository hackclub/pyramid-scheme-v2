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
    
    # Store user ID in session
    session[:user_id] = user.id
    Rails.logger.info "Set session[:user_id] = #{user.id} for user #{user.username}"
    
    # Redirect to birthday form if not provided, otherwise to dashboard
    if user.birthday_provided?
      redirect_to user_dashboard_path, notice: "Successfully logged in as #{user.username}!"
    else
      redirect_to users_birthday_path, notice: "Welcome #{user.username}! Please tell us your birthday to continue."
    end
  end

  def destroy
    session.clear
    redirect_to root_path, notice: "Successfully logged out!"
  end
end
