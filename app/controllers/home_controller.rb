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
    
    # Top referrers leaderboard (cached for performance)
    @top_referrers = Rails.cache.fetch("top_referrers_leaderboard", expires_in: 15.minutes) do
      User.joins(:ticket_transactions)
          .where(ticket_transactions: { status: 'approved' })
          .group('users.id')
          .select('users.username, SUM(ticket_transactions.amount) as total_tickets')
          .order('total_tickets DESC')
          .limit(10)
          .map { |user| { username: user.username.first(3) + '***', tickets: user.total_tickets } }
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
end
