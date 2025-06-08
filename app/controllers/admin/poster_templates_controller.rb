class Admin::PosterTemplatesController < ApplicationController
  before_action :require_admin
  before_action :set_campaign
  before_action :set_poster_template, only: [:show, :thumbnail, :edit, :update, :toggle, :destroy, :update_filename]
  
  def index
    @poster_templates = @campaign.poster_templates.order(:created_at)
  end
  
  def new
    @poster_template = @campaign.poster_templates.build
  end
  
  def create
    @poster_template = @campaign.poster_templates.build(poster_template_params)
    
    if @poster_template.save
      redirect_to admin_campaign_poster_templates_path(@campaign), notice: 'Poster template created successfully!'
    else
      render :new
    end
  end
  
  def edit
  end
  
  def update
    if @poster_template.update(poster_template_params)
      redirect_to admin_campaign_poster_templates_path(@campaign), notice: 'Poster template updated successfully!'
    else
      render :edit
    end
  end
  
  def toggle
    @poster_template.update!(active: !@poster_template.active)
    
    status = @poster_template.active? ? 'activated' : 'deactivated'
    redirect_to admin_campaign_poster_templates_path(@campaign), notice: "Template #{status} successfully!"
  end
  
  def show
    # Serve the poster template file directly
    if @poster_template.pdf.attached?
      redirect_to url_for(@poster_template.pdf), allow_other_host: true
    else
      redirect_to admin_campaign_poster_templates_path(@campaign), alert: "No file attached to this template."
    end
  end
  
  def thumbnail
    # Generate thumbnail using ActiveStorage representations
    if @poster_template.pdf.attached?
      begin
        # For PDFs, use representation to generate thumbnail from first page
        representation = @poster_template.pdf.representation(resize_to_limit: [80, 100])
        redirect_to url_for(representation)
      rescue => e
        Rails.logger.error "Thumbnail generation failed: #{e.message}"
        # Fallback: serve a generic placeholder SVG
        svg_content = %{
          <svg width="80" height="100" xmlns="http://www.w3.org/2000/svg">
            <rect width="80" height="100" fill="#FEF2F2"/>
            <rect x="10" y="10" width="60" height="80" fill="white" stroke="#EF4444" stroke-width="1"/>
            <text x="40" y="35" font-family="Arial" font-size="20" fill="#EF4444" text-anchor="middle">📄</text>
            <text x="40" y="55" font-family="Arial" font-size="8" fill="#EF4444" text-anchor="middle">PDF</text>
            <text x="40" y="70" font-family="Arial" font-size="6" fill="#B91C1C" text-anchor="middle">#{@poster_template.pdf.filename.to_s.truncate(12)}</text>
          </svg>
        }.strip
        
        send_data svg_content,
                  type: 'image/svg+xml',
                  disposition: 'inline'
      end
    else
      head :not_found
    end
  end

  def destroy
    @poster_template.destroy!
    redirect_to admin_campaign_poster_templates_path(@campaign), notice: "Template deleted successfully!"
  end
  
  def update_filename
    new_filename = params[:filename]&.strip
    
    if new_filename.blank?
      redirect_to edit_admin_campaign_poster_template_path(@campaign, @poster_template), alert: "Filename cannot be blank"
      return
    end
    
    begin
      @poster_template.update_filename(new_filename)
      redirect_to edit_admin_campaign_poster_template_path(@campaign, @poster_template), notice: "Filename updated successfully!"
    rescue => e
      Rails.logger.error "Failed to update filename: #{e.message}"
      redirect_to edit_admin_campaign_poster_template_path(@campaign, @poster_template), alert: "Failed to update filename"
    end
  end
  
  def preview
    # Generate preview PDF with current form parameters
    qr_x = params[:qr_x].to_i
    qr_y = params[:qr_y].to_i
    qr_width = params[:qr_width].to_i
    
    # Validate parameters
    if qr_x < 0 || qr_y < 0 || qr_width < 50
      render json: { error: "Invalid QR positioning parameters" }, status: :bad_request
      return
    end
    
    begin
      generator = PosterPdfGenerator.new(current_user)
      
      # Check if using existing template or new upload
      if params[:template_id].present?
        # Use existing template
        template = @campaign.poster_templates.find(params[:template_id])
        unless template.pdf.attached?
          render json: { error: "Template has no PDF attached" }, status: :bad_request
          return
        end
        
        # Generate preview using existing template
        result = generator.generate_preview_from_template(
          template: template,
          qr_x: qr_x,
          qr_y: qr_y, 
          qr_width: qr_width,
          sample_qr_url: "https://referrals.hackclub.com/preview123"
        )
      elsif params[:pdf].present?
        # Use new uploaded file
        uploaded_file = params[:pdf]
        
        result = generator.generate_preview_from_file(
          file_path: uploaded_file.tempfile.path,
          content_type: uploaded_file.content_type,
          qr_x: qr_x,
          qr_y: qr_y, 
          qr_width: qr_width,
          sample_qr_url: "https://referrals.hackclub.com/preview123"
        )
      else
        render json: { error: "No file uploaded or template specified" }, status: :bad_request
        return
      end
      
      send_data result[:data],
                filename: result[:filename],
                type: "application/pdf",
                disposition: "inline"
    rescue => e
      Rails.logger.error "Preview generation failed: #{e.message}"
      Rails.logger.error e.backtrace.join("\n")
      render json: { error: "Failed to generate preview: #{e.message}" }, status: :internal_server_error
    end
  end
  
  private
  
  def require_admin
    unless admin_user?
      redirect_to root_path, alert: "Access denied. Admin privileges required."
    end
  end
  
  def set_campaign
    @campaign = Campaign.find_by!(slug: params[:campaign_id])
  end
  
  def set_poster_template
    @poster_template = @campaign.poster_templates.find(params[:id])
  end
  
  def poster_template_params
    params.require(:poster_template).permit(:active, :qr_x, :qr_y, :qr_width, :pdf)
  end
end
