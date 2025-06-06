class DashboardController < ApplicationController
  include ActionView::Helpers::DateHelper
  before_action :require_login
  
  def show
    @user = current_user
    @visits = current_user.visits.includes(:user).recent.limit(20)
    @visit_stats = calculate_visit_stats
    @next_prize = calculate_next_prize(@visit_stats[:total_tickets])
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
  
  def poster
    require 'hexapdf'
    require 'rqrcode'
    
    # QR Code Configuration - Easily customizable
    qr_size = 200  # Size of QR code in points (made larger for debugging)
    qr_offset_x = 100  # Distance from left edge
    qr_offset_y = 100  # Distance from bottom edge
    
    # Generate QR code with qr=1 parameter for source detection
    qr_url = "#{current_user.referral_url}?qr=1"
    qr_code = RQRCode::QRCode.new(qr_url)
    qr_png = qr_code.as_png(size: 400, border_modules: 2)
    
    # Load the base PDF template
    base_pdf_path = Rails.root.join('app', 'assets', 'pdfs', 'base_template.pdf')
    doc = HexaPDF::Document.open(base_pdf_path)
    
    # Get the first page 
    page = doc.pages[0]
    
    # Page dimensions for reference
    page_width = page.box.width
    page_height = page.box.height
    
    # Create temporary file for QR code image
    temp_file = Tempfile.new(['qr_code', '.png'])
    temp_file.binmode
    temp_file.write(qr_png.to_blob)
    temp_file.close
    
    # Add QR code by appending to the page content stream
    qr_x = qr_offset_x
    qr_y = qr_offset_y
    
    # Add the image to the document
    image = doc.images.add(temp_file.path)
    
    # Add image to page resources
    page.resources[:XObject] ||= {}
    image_name = :"QRCode#{image.oid}"
    page.resources[:XObject][image_name] = image
    
    # Calculate scaling to achieve desired QR size
    scale_x = qr_size / image.width.to_f
    scale_y = qr_size / image.height.to_f
    
    # Create content stream to overlay the QR code
    # Use proper PDF graphics state and transformation matrix
    content_stream = <<~PDF
      q
      #{scale_x} 0 0 #{scale_y} #{qr_x} #{qr_y} cm
      /#{image_name} Do
      Q
    PDF
    
    # Append to existing page contents
    if page[:Contents].kind_of?(Array)
      page[:Contents] << doc.wrap(content_stream, type: :Stream)
    else
      page[:Contents] = [page[:Contents], doc.wrap(content_stream, type: :Stream)]
    end
    
    # Send PDF
    send_data doc.write_to_string,
              filename: "hackclub-summer-2025-#{current_user.username}.pdf",
              type: "application/pdf",
              disposition: "inline"
    
    # Clean up temporary file
    temp_file.unlink
  end
  
  private
  
  def calculate_visit_stats
    visits = current_user.visits
    visits_this_week = visits.where('created_at > ?', 1.week.ago)
    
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
      visits_today: visits.where('created_at > ?', 1.day.ago).count,
      visits_this_week: visits_this_week.count,
      tickets_this_week: tickets_this_week,
      unique_visitors_this_week: visits_this_week.select(:ip_address, :user_agent).distinct.count,
      top_countries: visits.geocoded
                          .where.not(country_name: [nil, ''])
                          .group(:country_name)
                          .count
                          .sort_by(&:last)
                          .reverse
                          .first(5)
    }
  end
  
  def calculate_next_prize(total_tickets)
    
    # Prize tiers from the homepage
    prizes = [
      { name: "Stickers & Swag", cost: 5, emoji: "🎁" },
      { name: "Raspberry Pi", cost: 25, emoji: "🥧" },
      { name: "iPad", cost: 100, emoji: "📱" },
      { name: "Framework Laptop", cost: 150, emoji: "💻" }
    ]
    
    # Find the next prize they can't afford yet
    next_prize = prizes.find { |prize| prize[:cost] > total_tickets }
    
    # If they can afford all prizes, show the most expensive one
    next_prize ||= prizes.last
    
    tickets_needed = [next_prize[:cost] - total_tickets, 0].max
    progress_percent = if next_prize[:cost] > 0
                        [(total_tickets.to_f / next_prize[:cost] * 100).round, 100].min
                      else
                        100
                      end
    
    {
      name: next_prize[:name],
      cost: next_prize[:cost],
      emoji: next_prize[:emoji],
      tickets_needed: tickets_needed,
      progress_percent: progress_percent
    }
  end
end
