class UsersController < ApplicationController
  before_action :require_login
  
  def birthday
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
