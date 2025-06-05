class HomeController < ApplicationController
  include ActionView::Helpers::DateHelper
  def index
    @recent_scans = Scan.includes(:user)
                       .recent
                       .limit(10)
    @unique_scan_count = Rails.cache.fetch("unique_scan_count", expires_in: 15.seconds) do
      Scan.select(:ip_address, :user_agent).distinct.count
    end
  end
  
  def scan_data
    scans = Scan.includes(:user).geocoded.recent.limit(100)
    
    data = scans.map do |scan|
      {
        id: scan.id,
        username: scan.user&.username || "Unknown",
        latitude: scan.latitude,
        longitude: scan.longitude,
        location: scan.location_display,
        device: scan.device_info,
        created_at: scan.created_at.iso8601,
        time_ago: time_ago_in_words(scan.created_at)
      }
    end
    
    render json: data
  end
end
