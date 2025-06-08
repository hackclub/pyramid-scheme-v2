class PosterPdfGenerator
  include Rails.application.routes.url_helpers
  
  # Configuration constants
  MIN_QUANTITY = 1
  MAX_QUANTITY = 100
  QR_SIZE = 120
  QR_OFFSET_X = 10
  QR_OFFSET_Y = 10
  
  def initialize(user)
    @user = user
  end
  
  def generate(quantity)
    validate_quantity!(quantity)
    
    require "hexapdf"
    require "rqrcode"
    
    qr_ids = @user.next_qr_ids(quantity)
    pdf_data = create_pdf_with_qr_codes(qr_ids)
    filename = generate_filename(quantity)
    
    { data: pdf_data, filename: filename }
  end
  
  def self.validation_message
    "Please specify between #{MIN_QUANTITY} and #{MAX_QUANTITY} posters."
  end
  
  def self.valid_quantity?(quantity)
    quantity >= MIN_QUANTITY && quantity <= MAX_QUANTITY
  end
  
  private
  
  def validate_quantity!(quantity)
    unless self.class.valid_quantity?(quantity)
      raise ArgumentError, self.class.validation_message
    end
  end
  
  def create_pdf_with_qr_codes(qr_ids)
    final_doc = HexaPDF::Document.new
    base_pdf_path = Rails.root.join("app", "assets", "pdfs", "base_template.pdf")
    
    qr_ids.each do |qr_id|
      add_page_with_qr_code(final_doc, base_pdf_path, qr_id)
    end
    
    final_doc.write_to_string
  end
  
  def add_page_with_qr_code(final_doc, base_pdf_path, qr_id)
    # Open template fresh to avoid canvas contamination
    template_doc = HexaPDF::Document.open(base_pdf_path)
    page = final_doc.import(template_doc.pages[0])
    final_doc.pages << page
    
    draw_qr_code_on_page(page, qr_id)
  end
  
  def draw_qr_code_on_page(page, qr_id)
    qr_url = "#{@user.referral_url}?qr=#{qr_id}"
    qr_code = RQRCode::QRCode.new(qr_url)
    
    canvas = page.canvas(type: :overlay)
    qr_modules = qr_code.modules
    module_size = QR_SIZE.to_f / qr_modules.size
    
    canvas.fill_color(0, 0, 0)
    
    qr_modules.each_with_index do |row, row_index|
      row.each_with_index do |module_dark, col_index|
        if module_dark
          x = QR_OFFSET_X + (col_index * module_size)
          y = QR_OFFSET_Y + ((qr_modules.size - row_index - 1) * module_size)
          canvas.rectangle(x, y, module_size, module_size).fill
        end
      end
    end
  end
  
  def generate_filename(quantity)
    if quantity == 1
      "hackclub-summer-2025-#{@user.username}.pdf"
    else
      "hackclub-summer-2025-#{@user.username}-custom-#{quantity}.pdf"
    end
  end
end
