class HomeController < ApplicationController
  def index
    @recent_scans = Scan.includes(:user)
                       .recent
                       .limit(10)
    @unique_scan_count = Rails.cache.fetch("unique_scan_count", expires_in: 15.seconds) do
      Scan.select(:ip_address, :user_agent).distinct.count
    end
  end
end
