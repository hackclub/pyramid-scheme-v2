class AdminController < ApplicationController
  before_action :require_admin
  
  def index
    @user_stats = {
      total_users: User.count,
      admin_users: User.where(admin: true).count,
      users_with_birthday: User.where.not(birthday: nil).count,
      users_under_18: User.joins("LEFT JOIN users birthday_check ON users.id = birthday_check.id")
                         .where("birthday IS NOT NULL AND EXTRACT(year FROM age(birthday)) <= 18").count
    }
    
    @visit_stats = {
      total_visits: Visit.count,
      unique_visitors: Visit.select(:ip_address, :user_agent).distinct.count,
      visits_today: Visit.where('created_at > ?', 1.day.ago).count,
      visits_this_week: Visit.where('created_at > ?', 1.week.ago).count,
      qr_visits: Visit.qr_code.count,
      link_visits: Visit.link.count
    }
    
    @recent_users = User.order(created_at: :desc).limit(10)
    @recent_visits = Visit.includes(:user).order(created_at: :desc).limit(10)
  end
  
  private
  
  def require_admin
    unless admin_user?
      redirect_to root_path, alert: "Access denied. Admin privileges required."
    end
  end
end
