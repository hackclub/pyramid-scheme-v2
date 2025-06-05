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
    
    @scan_stats = {
      total_scans: Scan.count,
      unique_visitors: Scan.select(:ip_address, :user_agent).distinct.count,
      scans_today: Scan.where('created_at > ?', 1.day.ago).count,
      scans_this_week: Scan.where('created_at > ?', 1.week.ago).count
    }
    
    @recent_users = User.order(created_at: :desc).limit(10)
    @recent_scans = Scan.includes(:user).order(created_at: :desc).limit(10)
  end
  
  private
  
  def require_admin
    unless admin_user?
      redirect_to root_path, alert: "Access denied. Admin privileges required."
    end
  end
end
