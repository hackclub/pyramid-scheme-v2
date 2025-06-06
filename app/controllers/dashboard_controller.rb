class DashboardController < ApplicationController
  include ActionView::Helpers::DateHelper
  before_action :require_login

  def show
    @user = current_user
    @visits = current_user.visits.includes(:user).recent.limit(20)
    @visit_stats = calculate_visit_stats
    @next_prize = calculate_next_prize(@visit_stats[:total_tickets])
    @all_prizes = Rails.cache.fetch("active_prizes_display", expires_in: 1.hour) do
      Prize.active.ordered_by_cost.includes(image_attachment: :blob).to_a
    end
  end

  def visit_data
    visits = current_user.visits.geocoded.recent.limit(100)

    data = visits.map do |visit|
      {
        id: visit.id,
        username: current_user.username,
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

  def prizes
    @user = current_user
    @visit_stats = calculate_visit_stats
    @total_tickets = @user.ticket_balance
    
    # Get all active prizes
    @all_prizes = Rails.cache.fetch("active_prizes_display", expires_in: 1.hour) do
      Prize.active.ordered_by_cost.includes(image_attachment: :blob).to_a
    end
    
    # Organize prizes by affordability
    @affordable_prizes = @all_prizes.select { |prize| prize.cost <= @total_tickets }
    @almost_there_prizes = @all_prizes.select { |prize| prize.cost > @total_tickets && prize.cost <= @total_tickets + 10 }
    @dream_prizes = @all_prizes.select { |prize| prize.cost > @total_tickets + 10 }
    
    # Calculate summary stats
    @affordable_count = @affordable_prizes.count
    @total_prize_count = @all_prizes.count
    @next_affordable_prize = @almost_there_prizes.first || @dream_prizes.first
  end

  def poster
    require "hexapdf"
    require "rqrcode"

    # QR Code Configuration - Easily customizable
    qr_size = 120  # Size of QR code in points
    qr_offset_x = 10  # Distance from left edge (try center-right)
    qr_offset_y = 10  # Distance from bottom edge (try upper area)

    # Generate QR code with qr=1 parameter for source detection
    qr_url = "#{current_user.referral_url}?qr=1"
    qr_code = RQRCode::QRCode.new(qr_url)

    # Load the base PDF template
    base_pdf_path = Rails.root.join("app", "assets", "pdfs", "base_template.pdf")
    doc = HexaPDF::Document.open(base_pdf_path)

    # Get the first page
    page = doc.pages[0]

    # Page dimensions for reference
    page_width = page.box.width
    page_height = page.box.height

    # Add QR code using HexaPDF's vector drawing approach
    qr_x = qr_offset_x
    qr_y = qr_offset_y

    # Create overlay canvas for adding content on top of existing page
    canvas = page.canvas(type: :overlay)

    # Draw QR code as vector rectangles
    qr_modules = qr_code.modules
    module_size = qr_size.to_f / qr_modules.size

    canvas.fill_color(0, 0, 0)  # Black color for QR modules

    qr_modules.each_with_index do |row, row_index|
      row.each_with_index do |module_dark, col_index|
        if module_dark
          x = qr_x + (col_index * module_size)
          y = qr_y + ((qr_modules.size - row_index - 1) * module_size)  # Flip Y coordinate
          canvas.rectangle(x, y, module_size, module_size).fill
        end
      end
    end

    # Send PDF
    send_data doc.write_to_string,
              filename: "hackclub-summer-2025-#{current_user.username}.pdf",
              type: "application/pdf",
              disposition: "inline"
  end

  private

  def calculate_visit_stats
    visits = current_user.visits
    visits_this_week = visits.where("created_at > ?", 1.week.ago)

    # Calculate tickets based on source and activity
    # QR code scans: 3 tickets each (higher engagement)
    # Link clicks: 1 ticket each (easier sharing)

    qr_visits = visits.qr_code.select(:ip_address, :user_agent).distinct
    link_visits = visits.link.select(:ip_address, :user_agent).distinct

    qr_visits_week = visits_this_week.qr_code.select(:ip_address, :user_agent).distinct
    link_visits_week = visits_this_week.link.select(:ip_address, :user_agent).distinct

    total_tickets = (qr_visits.count * 3) + (link_visits.count * 1)
    tickets_this_week = (qr_visits_week.count * 3) + (link_visits_week.count * 1)

    {
      total_visits: visits.count,
      total_tickets: total_tickets,
      unique_visitors: visits.select(:ip_address, :user_agent).distinct.count,
      qr_visits: qr_visits.count,
      link_visits: link_visits.count,
      visits_today: visits.where("created_at > ?", 1.day.ago).count,
      visits_this_week: visits_this_week.count,
      tickets_this_week: tickets_this_week,
      unique_visitors_this_week: visits_this_week.select(:ip_address, :user_agent).distinct.count,
      top_countries: visits.geocoded
                          .where.not(country_name: [ nil, "" ])
                          .group(:country_name)
                          .count
                          .sort_by(&:last)
                          .reverse
                          .first(5)
    }
  end

  def calculate_next_prize(total_tickets)
    # Get active prizes ordered by cost
    prizes = Rails.cache.fetch("active_prizes_by_cost", expires_in: 1.hour) do
      Prize.active.ordered_by_cost.to_a
    end
    
    return default_prize_data if prizes.empty?

    # Find the next prize they can't afford yet
    next_prize = prizes.find { |prize| prize.cost > total_tickets }

    # If they can afford all prizes, show the most expensive one
    next_prize ||= prizes.last

    tickets_needed = [ next_prize.cost - total_tickets, 0 ].max
    progress_percent = if next_prize.cost > 0
                        [ (total_tickets.to_f / next_prize.cost * 100).round, 100 ].min
    else
                        100
    end

    {
      name: next_prize.name,
      cost: next_prize.cost,
      emoji: next_prize.emoji,
      image: next_prize.image.attached? ? next_prize.image_variants[:card] : nil,
      description: next_prize.description,
      country_restrictions: next_prize.country_restrictions,
      tickets_needed: tickets_needed,
      progress_percent: progress_percent
    }
  end
  
  private
  
  def default_prize_data
    {
      name: "Amazing Prizes",
      cost: 1,
      emoji: "🎁",
      image: nil,
      description: "Check back soon for exciting prizes!",
      country_restrictions: nil,
      tickets_needed: 0,
      progress_percent: 100
    }
  end
end
