class PostersController < ApplicationController
  before_action :require_login

  def index
    @posters = current_user.posters.order(created_at: :desc)
  end

  def new
    @poster = current_user.posters.build
  end

  def create
    # Force JSON response for XHR requests
    request.format = :json if request.xhr?
    
    begin
      poster_result = create_poster_from_params
      
      if poster_result[:success]
        @poster = poster_result[:poster]
        
        # Temporarily disable background job to test if that's causing the hang
        # ProcessPosterJob.perform_later(@poster.id)
        
        render json: {
          id: @poster.id,
          status: @poster.status,
          qr_code_url: @poster.qr_code_url,
          redirect_url: user_dashboard_path
        }, status: :created
      else
        render json: { 
          error: poster_result[:error],
          field_errors: poster_result[:field_errors] || {}
        }, status: :unprocessable_entity
      end
      
    rescue => e
      Rails.logger.error "Poster creation error: #{e.message}"
      Rails.logger.error e.backtrace.join("\n")
      
      render json: { 
        error: "Unexpected server error: #{e.message}",
        field_errors: {}
      }, status: :internal_server_error
    end
  end

  def show
    @poster = current_user.posters.find(params[:id])
  end

  private

  def create_poster_from_params
    Rails.logger.info "=== Starting create_poster_from_params ==="
    
    # Handle file upload
    unless poster_params[:image].present?
      Rails.logger.error "No image file present"
      return {
        success: false,
        error: "Image file is required",
        field_errors: { image: ["can't be blank"] }
      }
    end

    Rails.logger.info "Image file present, building poster with file attachment..."

    # Validate location data
    unless poster_params[:latitude].present? && poster_params[:longitude].present?
      Rails.logger.error "Missing location data"
      return {
        success: false,
        error: "Location data is required",
        field_errors: {
          latitude: poster_params[:latitude].blank? ? ["can't be blank"] : [],
          longitude: poster_params[:longitude].blank? ? ["can't be blank"] : []
        }.reject { |k, v| v.empty? }
      }
    end

    # Create poster with uploaded file
    poster = build_poster_from_upload
    poster.campaign ||= Campaign.active.current.first

    Rails.logger.info "About to save poster with image..."
    save_result = poster.save
    Rails.logger.info "Save operation returned: #{save_result}"
    
    if save_result
      Rails.logger.info "Poster with image saved successfully!"
      {
        success: true,
        poster: poster
      }
    else
      Rails.logger.error "Poster save failed: #{poster.errors.full_messages}"
      {
        success: false,
        error: poster.errors.full_messages.join("; "),
        field_errors: poster.errors.messages.transform_values(&:dup)
      }
    end
  end

  def build_poster_from_upload
    uploaded_file = poster_params[:image]
    latitude = poster_params[:latitude].to_f
    longitude = poster_params[:longitude].to_f
    
    Rails.logger.info "Building poster with file: #{uploaded_file.class}, size: #{uploaded_file.size if uploaded_file.respond_to?(:size)}"
    
    # Build poster with uploaded file
    poster = current_user.posters.build(
      latitude: latitude,
      longitude: longitude
    )
    
    # Load entire uploaded file into memory, save to tmp, and use bytes for ActiveStorage
    begin
      Rails.logger.info "Loading file into memory..."
      
      # 1. Load entire uploaded file into memory
      file_content = if uploaded_file.respond_to?(:read)
        uploaded_file.read
      else
        uploaded_file.tempfile.read
      end
      
      Rails.logger.info "File loaded into memory, size: #{file_content.bytesize} bytes"
      
      # 2. Save it to tmp/foo.extension so we can inspect it
      file_extension = File.extname(uploaded_file.original_filename) if uploaded_file.respond_to?(:original_filename)
      file_extension ||= '.tmp'
      tmp_file_path = Rails.root.join("tmp", "foo#{file_extension}")
      
      File.open(tmp_file_path, 'wb') do |f|
        f.write(file_content)
      end
      Rails.logger.info "File saved to #{tmp_file_path}"
      
      # 3. Set raw image data for QR code processing
      Rails.logger.info "Setting raw image data for QR processing..."
      poster.set_raw_image_data(file_content)
      
      # 4. Use the full bytes in memory for the ActiveStorage file creation
      Rails.logger.info "Attaching image from memory bytes..."
      poster.image.attach(
        io: StringIO.new(file_content),
        filename: uploaded_file.original_filename || 'uploaded_file.tmp',
        content_type: uploaded_file.content_type || 'application/octet-stream'
      )
      Rails.logger.info "Image attached successfully from memory"
      
    rescue => e
      Rails.logger.error "Failed to process and attach image: #{e.message}"
      Rails.logger.error e.backtrace.join("\n")
      raise e
    end
    
    poster
  end



  def poster_params
    params.require(:poster).permit(:image, :latitude, :longitude)
  end
end
