class PostersController < ApplicationController
  before_action :require_login

  def index
    @posters = current_user.posters.order(created_at: :desc)
  end

  def new
    @poster = current_user.posters.build
  end

  def create
    request.format = :json if request.xhr?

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
    @poster.qr_code_url = qr_result[:qr_url]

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
  end

  def show
    @poster = current_user.posters.find(params[:id])
  end

  private

  def poster_params
    params.require(:poster).permit(:image, :latitude, :longitude)
  end
end
