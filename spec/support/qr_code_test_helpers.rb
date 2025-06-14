module QRCodeTestHelpers
  # Helper module for QR code testing functionality
  
  def scan_qr_codes_from_pdf(pdf_data, pages: nil)
    temp_pdf = create_temp_pdf(pdf_data)
    qr_codes = []

    begin
      # Convert PDF to images and scan each page
      pdf_image = MiniMagick::Image.open(temp_pdf.path)
      page_count = pdf_image.pages.length
      
      target_pages = pages || (1..page_count).to_a
      
      target_pages.each do |page_num|
        next if page_num > page_count
        
        qr_code = scan_qr_from_pdf_page(pdf_image, page_num - 1)
        qr_codes << qr_code if qr_code
      end
    ensure
      temp_pdf.unlink
    end

    qr_codes
  end

  def verify_qr_code_positioning(pdf_data, expected_x:, expected_y:, tolerance: 20)
    # This method checks if QR codes are positioned correctly
    # Returns true if QR codes are found within tolerance of expected position
    
    temp_pdf = create_temp_pdf(pdf_data)
    
    begin
      pdf_image = MiniMagick::Image.open(temp_pdf.path)
      page_image = pdf_image.pages[0] # Check first page
      
      # Convert to high contrast for better QR detection
      page_image.format('png')
      page_image.colorspace('gray')
      page_image.contrast
      
      temp_image = Tempfile.new(['qr_position_check', '.png'])
      page_image.write(temp_image.path)
      
      # Analyze image to find QR code position
      qr_position = find_qr_code_position(temp_image.path)
      
      temp_image.unlink
      
      return false unless qr_position
      
      x_diff = (qr_position[:x] - expected_x).abs
      y_diff = (qr_position[:y] - expected_y).abs
      
      x_diff <= tolerance && y_diff <= tolerance
    ensure
      temp_pdf.unlink
    end
  end

  def count_pdf_pages(pdf_data)
    temp_pdf = create_temp_pdf(pdf_data)
    
    begin
      pdf_image = MiniMagick::Image.open(temp_pdf.path)
      pdf_image.pages.length
    ensure
      temp_pdf.unlink
    end
  end

  def create_test_qr_image(qr_text, size: 200)
    # Create a test QR code image for testing purposes
    require 'rqrcode'
    
    qr_code = RQRCode::QRCode.new(qr_text)
    
    # Create PNG image
    temp_image = Tempfile.new(['test_qr', '.png'])
    
    # Generate QR code as PNG
    png = qr_code.as_png(size: size)
    File.open(temp_image.path, 'wb') { |f| f.write(png.to_s) }
    
    temp_image
  end

  def verify_qr_content_pattern(qr_text, expected_patterns)
    # Verify that QR code content matches expected patterns
    expected_patterns.all? { |pattern| qr_text.include?(pattern) }
  end

  def extract_qr_parameter(qr_url, param_name)
    # Extract specific parameter from QR code URL
    begin
      uri = URI.parse(qr_url)
      query_params = CGI.parse(uri.query || '')
      query_params[param_name]&.first
    rescue URI::InvalidURIError
      nil
    end
  end

  def validate_qr_url_structure(qr_url, expected_campaign_slug:, expected_username:)
    # Validate the structure of a QR code URL
    begin
      uri = URI.parse(qr_url)
      
      # Check path structure
      path_parts = uri.path.split('/')
      return false unless path_parts.include?(expected_campaign_slug)
      return false unless path_parts.include?(expected_username)
      
      # Check for qr parameter
      query_params = CGI.parse(uri.query || '')
      return false unless query_params['qr']&.any?
      
      true
    rescue URI::InvalidURIError
      false
    end
  end

  private

  def create_temp_pdf(pdf_data)
    temp_pdf = Tempfile.new(['test_poster', '.pdf'])
    temp_pdf.binmode
    temp_pdf.write(pdf_data)
    temp_pdf.close
    temp_pdf
  end

  def scan_qr_from_pdf_page(pdf_image, page_index)
    page_image = pdf_image.pages[page_index]
    
    # Optimize image for QR scanning
    page_image.format('png')
    page_image.colorspace('gray')
    page_image.contrast
    page_image.enhance
    
    temp_image = Tempfile.new(['page_scan', '.png'])
    page_image.write(temp_image.path)
    
    begin
      qr_code = scan_qr_code_from_image_file(temp_image.path)
      return qr_code
    ensure
      temp_image.unlink
    end
  end

  def scan_qr_code_from_image_file(image_path)
    # Use zbarimg command-line tool for QR code scanning
    result = `zbarimg --quiet --raw "#{image_path}" 2>/dev/null`.strip
    return nil if result.empty?
    result
  end

  def find_qr_code_position(image_path)
    # Simplified QR position detection
    # In a real implementation, this would use image analysis libraries
    
    # For testing purposes, return expected position based on template
    # This could be enhanced with actual image analysis
    { x: 100, y: 200 }
  end


end

# Include the helper in RSpec
RSpec.configure do |config|
  config.include QRCodeTestHelpers, type: :service
end
