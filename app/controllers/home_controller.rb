class HomeController < ApplicationController
  include ActionView::Helpers::DateHelper
  skip_before_action :require_login_for_authenticated_routes
  def index
    @recent_visits = Visit.includes(:user)
                          .recent
                          .limit(10)
    
    @unique_visit_count = Rails.cache.fetch("unique_visit_count", expires_in: 15.seconds) do
      Visit.select(:ip_address, :user_agent).distinct.count
    end
    
    @featured_prizes = Rails.cache.fetch("featured_prizes_homepage", expires_in: 1.hour) do
      Prize.active.ordered_by_cost.includes(image_attachment: :blob).limit(4).to_a
    end
    
    @recent_posters = Poster.approved
                            .includes(image_attachment: :blob)
                            .order(created_at: :desc)
                            .limit(6)
    
    # Real stats for homepage (cache per timezone)
    cache_key = "homepage_stats_#{Time.zone.name.parameterize}"
    @stats = Rails.cache.fetch(cache_key, expires_in: 5.minutes) do
      {
        posters_today: Poster.where(created_at: Time.zone.today.all_day).count,
        visits_this_week: Visit.where(created_at: 1.week.ago..Time.zone.now).count,
        total_visits: Visit.count,
        total_users: User.count,
        total_posters: Poster.approved.count,
        total_prizes: Prize.active.count,
        countries_reached: Visit.where.not(country_name: nil).distinct.count(:country_name)
      }
    end
    
    # Get all active campaigns for referral links
    @active_campaigns = Campaign.active.current.ordered
    
    # Sample referral URL for non-logged in users
    @sample_referral_url = if @active_campaigns.any?
      "#{request.base_url}/#{@active_campaigns.first.slug}/YOUR-CODE"
    else
      "#{request.base_url}/campaign/YOUR-CODE"
    end
    
    # Top referrers leaderboards (cached for performance)
    @top_referrers_today = Rails.cache.fetch("top_referrers_today_leaderboard", expires_in: 5.minutes) do
      get_leaderboard_data(1.day.ago..Time.current, 5)
    end
    
    @top_referrers_all_time = Rails.cache.fetch("top_referrers_all_time_leaderboard", expires_in: 15.minutes) do
      get_leaderboard_data(nil, 10)
    end
  end
  
  def visit_data
    visits = Visit.includes(:user).geocoded.recent.limit(100)
    
    data = visits.map do |visit|
      {
        id: visit.id,
        username: visit.user&.username || "Unknown",
        latitude: visit.latitude,
        longitude: visit.longitude,
        location: visit.location_display,
        device: visit.device_info,
        source: visit.source,
        created_at: visit.created_at.iso8601,
        time_ago: time_ago_in_words(visit.created_at)
      }
    end
    
    render json: data
  end
  
  private
  
  def get_leaderboard_data(date_range, limit)
    # Get users with ticket transactions in the specified date range
    base_query = User.joins(:ticket_transactions)
                     .where(ticket_transactions: { status: 'approved' })
    
    # Apply date filter if specified
    if date_range
      base_query = base_query.where(ticket_transactions: { created_at: date_range })
    end
    
    # Get users with their ticket totals
    users_with_tickets = base_query.group('users.id')
                                  .select('users.id, users.username, SUM(ticket_transactions.amount) as total_tickets')
                                  .order('total_tickets DESC')
                                  .limit(limit)
    
    # For each user, get additional metrics
    users_with_tickets.map do |user|
      user_record = User.find(user.id)
      
      # Get poster count (approved posters)
      poster_count = user_record.posters.approved.count
      
      # Get referral counts
      total_signups = user_record.referred_sign_ups.count
      qualified_signups = user_record.referred_sign_ups.with_qualified_signups.count
      
      {
        username: user.username,
        tickets: user.total_tickets.to_i,
        posters: poster_count,
        signups: total_signups,
        qualified_signups: qualified_signups
      }
    end
  end
end
