class PostersController < ApplicationController
  include ActionView::Helpers::DateHelper
  include Rails.application.routes.url_helpers
  before_action :require_login, except: [:index, :map_data]

  def index
    # Show the global posters map with recent activity
    @recent_activity = Poster.approved
                             .includes(:user, image_attachment: :blob)
                             .order(created_at: :desc)
                             .limit(5)
    
    # Pre-calculate stats for performance
    @stats = {
      total_posters: Poster.approved.count,
      posters_today: Poster.approved.where('created_at >= ?', 1.day.ago).count,
      scans_this_hour: Visit.where('created_at >= ?', 1.hour.ago).count,
      posters_with_scans: Poster.approved.includes(:user).select { |p| p.visits.any? }.count,
      countries_count: Poster.approved.select(:country).distinct.count,
      total_scans: Poster.approved.includes(:user).sum { |p| p.visits.count }
    }
    @stats[:avg_scans] = (@stats[:total_scans] / [@stats[:total_posters], 1].max.to_f).round(1)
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

  def map_data
    # Get approved posters with location data for the map
    posters = Poster.approved
                    .includes(image_attachment: :blob)
                    .where.not(latitude: nil, longitude: nil)
                    .order(created_at: :desc)
                    .limit(500) # Limit to prevent performance issues
    
    data = posters.map do |poster|
      {
        id: poster.id,
        latitude: poster.latitude,
        longitude: poster.longitude,
        location: poster.location_display,
        thumbnail_url: poster.image.attached? ? rails_blob_url(poster.image_variants[:thumbnail]) : nil,
        full_image_url: poster.image.attached? ? rails_blob_url(poster.image) : nil,
        scan_count: poster.visits.count,
        created_at: poster.created_at.iso8601,
        time_ago: time_ago_in_words(poster.created_at)
      }
    end
    
    render json: data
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
