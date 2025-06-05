class DashboardController < ApplicationController
  include ActionView::Helpers::DateHelper
  before_action :require_login
  
  def show
    @user = current_user
    @scans = current_user.scans.includes(:user).recent.limit(20)
    @scan_stats = calculate_scan_stats
  end
  
  def scan_data
    scans = current_user.scans.geocoded.recent.limit(100)
    
    data = scans.map do |scan|
      {
        id: scan.id,
        username: current_user.username,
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
  
  def poster
    require 'hexapdf'
    require 'rqrcode'
    
    # Generate QR code
    qr_code = RQRCode::QRCode.new(current_user.referral_url)
    qr_png = qr_code.as_png(size: 400, border_modules: 2)
    
    # Create PDF document
    doc = HexaPDF::Document.new
    page = doc.pages.add
    canvas = page.canvas
    
    # Page dimensions (8.5" x 11" = 612 x 792 points)
    page_width = 612
    page_height = 792
    
    # Header - "Hack Club Summer 2025"
    y_pos = page_height - 100
    canvas.font("Helvetica", size: 36, variant: :bold)
    canvas.fill_color(0, 85/255.0, 204/255.0)
    title_text = "Hack Club Summer 2025"
    # Approximate centering for title (36pt font, rough estimate)
    canvas.text(title_text, at: [150, y_pos])
    
    # Subtitle
    y_pos -= 50
    canvas.font("Helvetica", size: 18)
    canvas.fill_color(0, 0, 0)
    subtitle_text = "Join the coolest coding event of the summer!"
    # Approximate centering for subtitle (18pt font, rough estimate)
    canvas.text(subtitle_text, at: [100, y_pos])
    
    # QR Code
    y_pos -= 80
    qr_size = 200
    x_position = (page_width - qr_size) / 2
    
    # Create temporary file for QR code image
    temp_file = Tempfile.new(['qr_code', '.png'])
    temp_file.binmode
    temp_file.write(qr_png.to_blob)
    temp_file.close
    
    image = doc.images.add(temp_file.path)
    canvas.image(image, at: [x_position, y_pos - qr_size], width: qr_size)
    
    # Instructions below QR code
    y_pos -= qr_size + 40
    canvas.font("Helvetica", size: 14, variant: :bold)
    canvas.fill_color(0, 0, 0)
    instruction_text = "Scan this QR code to join!"
    canvas.text(instruction_text, at: [220, y_pos])
    
    # URL
    y_pos -= 30
    canvas.font("Helvetica", size: 12)
    canvas.fill_color(102/255.0, 102/255.0, 102/255.0)
    url_text = "Or visit: #{current_user.referral_url}"
    canvas.text(url_text, at: [150, y_pos])
    
    # Referral info
    y_pos -= 40
    canvas.font("Helvetica", size: 10)
    canvas.fill_color(153/255.0, 153/255.0, 153/255.0)
    referral_text = "Referred by: #{current_user.username} (#{current_user.name})"
    canvas.text(referral_text, at: [200, y_pos])
    
    # Features section
    y_pos -= 50
    canvas.font("Helvetica", size: 14, variant: :bold)
    canvas.fill_color(0, 0, 0)
    features_text = "What you'll get:"
    canvas.text(features_text, at: [250, y_pos])
    
    # Feature list
    y_pos -= 30
    canvas.font("Helvetica", size: 11)
    canvas.fill_color(0, 0, 0)
    features = [
      "• Learn to code with friends from around the world",
      "• Build amazing projects you can be proud of", 
      "• Win awesome prizes like iPads, laptops, and more",
      "• Join a community of 50,000+ teen developers",
      "• Get mentorship from experienced developers"
    ]
    
    features.each do |feature|
      canvas.text(feature, at: [100, y_pos])
      y_pos -= 20
    end
    
    # Footer
    y_pos -= 30
    canvas.font("Helvetica", size: 10, variant: :italic)
    canvas.fill_color(102/255.0, 102/255.0, 102/255.0)
    footer_text = "For ages 18 and under • ID verification required for prizes"
    canvas.text(footer_text, at: [120, y_pos])
    
    y_pos -= 20
    canvas.fill_color(0, 85/255.0, 204/255.0)
    hackclub_text = "hackclub.com"
    canvas.text(hackclub_text, at: [265, y_pos])
    
    # Send PDF
    send_data doc.write_to_string,
              filename: "hackclub-summer-2025-#{current_user.username}.pdf",
              type: "application/pdf",
              disposition: "inline"
    
    # Clean up temporary file
    temp_file.unlink
  end
  
  private
  
  def calculate_scan_stats
    scans = current_user.scans
    
    {
      total_scans: scans.count,
      unique_visitors: scans.select(:ip_address, :user_agent).distinct.count,
      scans_today: scans.where('created_at > ?', 1.day.ago).count,
      scans_this_week: scans.where('created_at > ?', 1.week.ago).count,
      top_countries: scans.geocoded
                          .where.not(country_name: [nil, ''])
                          .group(:country_name)
                          .count
                          .sort_by(&:last)
                          .reverse
                          .first(5)
    }
  end
end
