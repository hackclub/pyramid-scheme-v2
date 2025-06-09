class PosterPdfGenerator
  include Rails.application.routes.url_helpers
  
  # Configuration constants
  MIN_QUANTITY = 1
  MAX_QUANTITY = 100
  DEFAULT_QR_SIZE = 120
  DEFAULT_QR_OFFSET_X = 10
  DEFAULT_QR_OFFSET_Y = 10
  
  def initialize(user, poster_template: nil)
    @user = user
    @poster_template = poster_template
  end
  
  def generate(quantity, campaign:)
    validate_quantity!(quantity)
    
    require "hexapdf"
    require "rqrcode"
    
    qr_ids = @user.next_qr_ids(quantity)
    pdf_data = create_pdf_with_qr_codes(qr_ids, campaign)
    filename = generate_filename(quantity, campaign)
    
    { data: pdf_data, filename: filename }
  end
  
  # Generate a preview poster with specified parameters (no QR ID assignment)
  def generate_preview(qr_x:, qr_y:, qr_width:, sample_qr_url: nil)
    require "hexapdf"
    require "rqrcode"
    
    sample_url = sample_qr_url || "https://referrals.hackclub.com/preview123"
    pdf_data = create_preview_pdf(sample_url, qr_x, qr_y, qr_width)
    filename = "#{@poster_template&.campaign&.slug || 'preview'}-template-preview.pdf"
    
    { data: pdf_data, filename: filename }
  end
  
  # Generate a preview poster from a direct file path (for admin preview)
  def generate_preview_from_file(file_path:, content_type:, qr_x:, qr_y:, qr_width:, sample_qr_url: nil)
    require "hexapdf"
    require "rqrcode"
    
    sample_url = sample_qr_url || "https://referrals.hackclub.com/preview123"
    pdf_data = create_preview_pdf_from_file(file_path, content_type, sample_url, qr_x, qr_y, qr_width)
    filename = "template-preview.pdf"
    
    { data: pdf_data, filename: filename }
  end

  # Generate a preview poster from an existing template (for admin edit preview)
  def generate_preview_from_template(template:, qr_x:, qr_y:, qr_width:, sample_qr_url: nil)
    require "hexapdf"
    require "rqrcode"
    
    # Temporarily set the template for this preview
    original_template = @poster_template
    @poster_template = template
    
    begin
      sample_url = sample_qr_url || "https://referrals.hackclub.com/preview123"
      pdf_data = create_preview_pdf(sample_url, qr_x, qr_y, qr_width)
      filename = "#{template.filename || 'template'}-preview.pdf"
      
      { data: pdf_data, filename: filename }
    ensure
      # Restore original template
      @poster_template = original_template
    end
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
  
  def create_pdf_with_qr_codes(qr_ids, campaign)
    final_doc = HexaPDF::Document.new
    
    # Variables for template configuration
    template_xobject = nil
    page_width = nil
    page_height = nil
    qr_x = nil
    qr_y = nil 
    qr_width = nil
    
    # Load template once and convert to Form XObject for efficient reuse
    if @poster_template&.pdf&.attached?
      # Cache the blob path by opening it once and keeping it alive for the duration
      @poster_template.pdf.blob.open do |tempfile|
        if @poster_template.pdf.content_type == 'application/pdf'
          # Import template and convert to Form XObject
          template_doc = HexaPDF::Document.open(tempfile.path)
          template_page = template_doc.pages[0]
          
          # Get the exact media box dimensions for proper scaling
          media_box = template_page.box(:media)
          page_width = media_box.width
          page_height = media_box.height
          
          # Create Form XObject and ensure it uses the full page dimensions
          form_xobject = template_page.to_form_xobject
          # Set the BBox to match the media box exactly to prevent margins
          form_xobject[:BBox] = [media_box.left, media_box.bottom, media_box.right, media_box.top]
          template_xobject = final_doc.import(form_xobject)
        else
          # For images, create Form XObject with image
          page_width = 612  # US Letter width
          page_height = 792 # US Letter height
          template_xobject = create_image_form_xobject(final_doc, tempfile.path, page_width, page_height)
        end
        
        qr_x = @poster_template.qr_x
        qr_y = @poster_template.qr_y  
        qr_width = @poster_template.qr_width
      end
    else
      # Fall back to default template
      base_pdf_path = Rails.root.join("app", "assets", "pdfs", "base_template.pdf")
      template_doc = HexaPDF::Document.open(base_pdf_path)
      template_page = template_doc.pages[0]
      template_xobject = final_doc.import(template_page.to_form_xobject)
      page_width = template_page.box(:media).width
      page_height = template_page.box(:media).height
      qr_x = DEFAULT_QR_OFFSET_X
      qr_y = DEFAULT_QR_OFFSET_Y
      qr_width = DEFAULT_QR_SIZE
    end
    
    # Generate pages using the Form XObject
    qr_ids.each do |qr_id|
      base_url = @user.referral_url(campaign)
      qr_url = "#{base_url}?qr=#{qr_id}"
      add_page_with_form_xobject(final_doc, template_xobject, page_width, page_height, qr_url, qr_x, qr_y, qr_width)
    end
    
    final_doc.write_to_string(optimize: true)
  end
  
  def create_preview_pdf(qr_url, qr_x, qr_y, qr_width)
    final_doc = HexaPDF::Document.new
    add_page_with_qr_code(final_doc, qr_url, qr_x, qr_y, qr_width)
    final_doc.write_to_string
  end
  
  def create_preview_pdf_from_file(file_path, content_type, qr_url, qr_x, qr_y, qr_width)
    final_doc = HexaPDF::Document.new
    
    if content_type == 'application/pdf'
      # Import from PDF file
      template_doc = HexaPDF::Document.open(file_path)
      page = final_doc.import(template_doc.pages[0])
    else
      # Create page from image file
      page = create_page_from_image_file(final_doc, file_path)
    end
    
    final_doc.pages << page
    draw_qr_code_on_page(page, qr_url, qr_x, qr_y, qr_width)
    final_doc.write_to_string
  end
  
  def add_page_with_qr_code(final_doc, qr_url, qr_x = nil, qr_y = nil, qr_width = nil)
    # Use poster template if available, otherwise fall back to default template
    if @poster_template&.pdf&.attached?
      page = import_template_page(final_doc, @poster_template.pdf)
      qr_x ||= @poster_template.qr_x
      qr_y ||= @poster_template.qr_y  
      qr_width ||= @poster_template.qr_width
    else
      # Fall back to default template
      base_pdf_path = Rails.root.join("app", "assets", "pdfs", "base_template.pdf")
      template_doc = HexaPDF::Document.open(base_pdf_path)
      page = final_doc.import(template_doc.pages[0])
      qr_x ||= DEFAULT_QR_OFFSET_X
      qr_y ||= DEFAULT_QR_OFFSET_Y
      qr_width ||= DEFAULT_QR_SIZE
    end
    
    final_doc.pages << page
    draw_qr_code_on_page(page, qr_url, qr_x, qr_y, qr_width)
  end
  
  def import_template_page(final_doc, image_attachment)
    # Create a temporary file from the ActiveStorage attachment
    image_attachment.blob.open do |tempfile|
      if image_attachment.content_type == 'application/pdf'
        # Import from PDF template
        template_doc = HexaPDF::Document.open(tempfile.path)
        final_doc.import(template_doc.pages[0])
      else
        # For image files, create a PDF page with the image
        create_page_from_image(final_doc, tempfile.path)
      end
    end
  end



  def add_page_with_form_xobject(final_doc, template_xobject, page_width, page_height, qr_url, qr_x, qr_y, qr_width)
    # Create a new page with the same dimensions as the template
    page = final_doc.pages.add([0, 0, page_width, page_height])
    canvas = page.canvas
    
    # Draw the template content using Form XObject, ensuring it fills the entire page
    # Scale and position the XObject to match the page dimensions exactly
    canvas.xobject(template_xobject, at: [0, 0], width: page_width, height: page_height)
    
    # Draw QR code on top
    draw_qr_code_on_canvas(canvas, qr_url, qr_x, qr_y, qr_width)
  end

  def create_image_form_xobject(final_doc, image_path, page_width = 612, page_height = 792)
    # Create a Form XObject that contains the image with the correct bounding box
    form = final_doc.add({Type: :XObject, Subtype: :Form, BBox: [0, 0, page_width, page_height]})
    form_canvas = form.canvas
    
    # Add the image to the Form XObject, filling the entire bounding box
    image = final_doc.images.add(image_path)
    form_canvas.image(image, at: [0, 0], width: page_width, height: page_height)
    
    form
  end

  def draw_qr_code_on_canvas(canvas, qr_url, qr_x, qr_y, qr_width)
    qr_code = RQRCode::QRCode.new(qr_url)
    qr_modules = qr_code.modules
    module_size = qr_width.to_f / qr_modules.size
    
    canvas.fill_color(0, 0, 0) # Black for QR code
    
    qr_modules.each_with_index do |row, row_index|
      row.each_with_index do |module_dark, col_index|
        if module_dark
          x = qr_x + (col_index * module_size)
          y = qr_y + ((qr_modules.size - row_index - 1) * module_size)
          canvas.rectangle(x, y, module_size, module_size).fill
        end
      end
    end
  end
  
  def create_page_from_image(final_doc, image_path)
    # Create a new page and place the image
    page = final_doc.pages.add([612, 792]) # US Letter size
    canvas = page.canvas
    
    # Load and place the image to fill the page
    image = final_doc.images.add(image_path)
    canvas.image(image, at: [0, 0], width: 612, height: 792)
    
    page
  end
  
  def create_page_from_image_file(final_doc, image_path)
    # Create a new page and place the image
    page = final_doc.pages.add([612, 792]) # US Letter size
    canvas = page.canvas
    
    # Load and place the image to fill the page
    image = final_doc.images.add(image_path)
    canvas.image(image, at: [0, 0], width: 612, height: 792)
    
    page
  end
  
  def draw_qr_code_on_page(page, qr_url, qr_x, qr_y, qr_width)
    qr_code = RQRCode::QRCode.new(qr_url)
    
    canvas = page.canvas(type: :overlay)
    qr_modules = qr_code.modules
    module_size = qr_width.to_f / qr_modules.size
    
    canvas.fill_color(0, 0, 0)
    
    qr_modules.each_with_index do |row, row_index|
      row.each_with_index do |module_dark, col_index|
        if module_dark
          x = qr_x + (col_index * module_size)
          y = qr_y + ((qr_modules.size - row_index - 1) * module_size)
          canvas.rectangle(x, y, module_size, module_size).fill
        end
      end
    end
  end
  
  def generate_filename(quantity, campaign)
    filename_campaign = campaign.slug || 'poster'
    if quantity == 1
      "#{filename_campaign}-poster-#{@user.username}.pdf"
    else
      "#{filename_campaign}-posters-#{@user.username}-custom-#{quantity}.pdf"
    end
  end
end
