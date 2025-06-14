class QrCodeValidationService
  def initialize(uploaded_file)
    @uploaded_file = uploaded_file
  end

  def call
    begin
      temp_file = create_temp_file
      
      qr_content = `zbarimg -q --nodbus --raw "#{temp_file.path}" 2>/dev/null`.strip
      
      return { success: false, error: "No QR code detected" } if qr_content.blank?
      return { success: false, error: "QR code does not contain a valid URL: #{qr_content}" } unless valid_url?(qr_content)
      
      { success: true, qr_url: qr_content }
    rescue => e
      { success: false, error: "Failed to process image: #{e.message}" }
    ensure
      temp_file&.unlink
      rewind_file
    end
  end

  private

  def create_temp_file
    return nil if @uploaded_file.nil?
    
    temp_file = Tempfile.new(['qr', '.jpg'])
    temp_file.binmode
    
    case @uploaded_file
    when ActiveStorage::Blob
      # Download blob data
      temp_file.write(@uploaded_file.download)
    when ActiveStorage::Attached::One
      # Get the blob and download it
      if @uploaded_file.attached?
        temp_file.write(@uploaded_file.blob.download)
      else
        raise "No file attached"
      end
    when String
      # Handle binary string data
      temp_file.write(@uploaded_file)
    else
      # Handle file-like objects (ActionDispatch::Http::UploadedFile, Tempfile, etc.)
      if @uploaded_file.respond_to?(:read)
        temp_file.write(@uploaded_file.read)
      else
        raise "Unsupported file type: #{@uploaded_file.class}"
      end
    end
    
    temp_file.close
    temp_file
  end

  def rewind_file
    case @uploaded_file
    when ActiveStorage::Blob, ActiveStorage::Attached::One, String
      # These don't need rewinding
      nil
    else
      @uploaded_file.rewind if @uploaded_file.respond_to?(:rewind)
    end
  end

  def valid_url?(string)
    uri = URI.parse(string)
    uri.is_a?(URI::HTTP) || uri.is_a?(URI::HTTPS)
  rescue URI::InvalidURIError
    false
  end
end
