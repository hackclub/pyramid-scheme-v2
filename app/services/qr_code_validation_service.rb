require 'zbar'

class QrCodeValidationService
  def initialize(image_file_or_data)
    @image_file_or_data = image_file_or_data
  end

  def call
    begin
      # Get image data
      image_data = get_image_data
      
      # Process with ZBar to find QR codes
      symbols = ZBar::Image.from_blob(image_data).process
      
      # Filter for QR codes only
      qr_symbols = symbols.select { |s| s.symbology == 'QR-Code' }
      
      if qr_symbols.empty?
        return {
          success: false,
          qr_url: nil,
          error: "No QR code detected in the image."
        }
      end
      
      qr_content = qr_symbols.first.data
      
      if valid_url?(qr_content)
        {
          success: true,
          qr_url: qr_content,
          error: nil
        }
      else
        {
          success: false,
          qr_url: nil,
          error: "QR code does not contain a valid URL. Found: #{qr_content.truncate(50)}"
        }
      end
      
    rescue => e
      {
        success: false,
        qr_url: nil,
        error: "Failed to process image: #{e.message}"
      }
    end
  end

  private

  def get_image_data
    if @image_file_or_data.is_a?(String)
      @image_file_or_data
    else
      @image_file_or_data.blob.download
    end
  end
  
  def valid_url?(string)
    uri = URI.parse(string)
    uri.is_a?(URI::HTTP) || uri.is_a?(URI::HTTPS)
  rescue URI::InvalidURIError
    false
  end
end
