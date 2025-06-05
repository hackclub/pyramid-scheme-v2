class UsersController < ApplicationController
  skip_before_action :require_login_for_authenticated_routes
  before_action :require_login
  
  def birthday
    Rails.logger.info "Birthday action: session[:user_id] = #{session[:user_id]}, logged_in? = #{logged_in?}"
    
    # Handle case where user just completed OAuth but session isn't persisting
    unless logged_in?
      redirect_to root_path, alert: "Session expired. Please log in again."
      return
    end
    
    redirect_to user_dashboard_path if current_user.birthday_provided?
  end
  
  def update_birthday
    if current_user.update(birthday_params)
      redirect_to user_dashboard_path, notice: "Thank you! Your date of birth has been saved."
    else
      render :birthday, status: :unprocessable_entity
    end
  end
  
  private
  
  def birthday_params
    params.require(:user).permit(:birthday)
  end
end
