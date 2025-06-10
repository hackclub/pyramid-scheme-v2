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
    @recent_posters = Rails.cache.fetch("recent_posters_homepage", expires_in: 5.minutes) do
      Poster.approved
            .includes(:visits, image_attachment: :blob)
            .order(created_at: :desc)
            .limit(6)
            .to_a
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
