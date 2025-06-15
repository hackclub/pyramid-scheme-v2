class PostersController < ApplicationController
  before_action :require_login

  def index
    # TODO: Decide what to show on the main posters index page
    # For now, redirect to mine
    redirect_to mine_posters_path
  end

  def mine
    @posters = current_user.posters.order(
      Arel.sql("CASE status WHEN 'pending' THEN 1 WHEN 'approved' THEN 2 WHEN 'rejected' THEN 3 END"),
      created_at: :desc
    )
  end

  def new
    @poster = current_user.posters.build
  end

  def create
    request.format = :json if request.xhr?

    begin
      # Validate QR code first
      if params[:poster][:image].present?
        qr_result = QrCodeValidationService.new(params[:poster][:image]).call
        unless qr_result[:success]
          return render json: { error: qr_result[:error] }, status: :unprocessable_entity
        end
      end

      # Create poster
      @poster = current_user.posters.build(poster_params)
      @poster.campaign = Campaign.active.current.first
      @poster.qr_code_url = qr_result[:qr_url] if qr_result
      @poster.qr_id = extract_qr_id_from_url(qr_result[:qr_url]) if qr_result

      if @poster.save
        # Run AI analysis synchronously
        ai_result = PosterAnalysisService.new(@poster).call
        
        # Update poster with AI analysis results
        @poster.update!(
          indoor_outdoor: ai_result[:indoor_outdoor],
          poster_detected: ai_result[:poster_detected],
          properly_adhered: ai_result[:properly_adhered],
          recommendation: ai_result[:recommendation],
          reasoning: ai_result[:reasoning],
          analyzed_at: Time.current
        )
        
        # If AI recommends rejection, mark poster as rejected and return error
        if ai_result[:recommendation] == 'reject'
          @poster.update!(status: 'rejected')
          return render json: { 
            error: "Poster rejected: #{ai_result[:reasoning]}" 
          }, status: :unprocessable_entity
        end
        
        # Queue background jobs for approved posters
        ReverseGeocodePosterJob.perform_later(@poster.id)
        
        render json: { id: @poster.id, status: @poster.status }, status: :created
      else
        render json: { error: @poster.errors.full_messages.to_sentence }, status: :unprocessable_entity
      end
    rescue => e
      Rails.logger.error "Poster creation failed: #{e.message}"
      render json: { error: "Unexpected server error occurred" }, status: :internal_server_error
    end
  end

  def show
    @poster = current_user.posters.find(params[:id])
  end

  private

  def poster_params
    params.require(:poster).permit(:image, :latitude, :longitude)
  end

  def extract_qr_id_from_url(url)
    # Extract QR ID from URL like "https://hackclub.win/athena-award/a?qr=nd" -> "nd"
    return nil unless url.present?
    
    uri = URI.parse(url)
    params = CGI.parse(uri.query || '')
    params['qr']&.first
  rescue URI::InvalidURIError
    nil
  end
end
