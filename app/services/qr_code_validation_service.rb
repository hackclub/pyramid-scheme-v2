class QrCodeValidationService
  def initialize(uploaded_file)
    @uploaded_file = uploaded_file
  end

  def call
    temp_file = create_temp_file

    begin
      qr_content = `zbarimg -q --nodbus --raw "#{temp_file.path}" 2>/dev/null`.strip
      
      return { success: false, error: "No QR code detected" } if qr_content.blank?
      return { success: false, error: "QR code must contain a valid URL" } unless valid_url?(qr_content)
      
      { success: true, qr_url: qr_content }
    ensure
      temp_file&.unlink
      @uploaded_file.rewind if @uploaded_file.respond_to?(:rewind)
    end
  end

  private

  def create_temp_file
    temp_file = Tempfile.new(['qr', '.jpg'])
    temp_file.binmode
    temp_file.write(@uploaded_file.read)
    temp_file.close
    temp_file
  end

  def valid_url?(string)
    uri = URI.parse(string)
    uri.is_a?(URI::HTTP) || uri.is_a?(URI::HTTPS)
  rescue URI::InvalidURIError
    false
  end
end
