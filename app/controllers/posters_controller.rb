class PostersController < ApplicationController
  before_action :require_login

  def index
    @posters = current_user.posters.order(created_at: :desc)
  end

  def new
    # This action now renders the single-page uploader application
    @poster = current_user.posters.build
  end

  def create
    @poster = current_user.posters.build(poster_params)
    
    # Simple campaign assignment for now. Could be enhanced later.
    @poster.campaign ||= Campaign.active.current.first

    if @poster.save
      # Enqueue background jobs for analysis
      ProcessPosterJob.perform_later(@poster.id)
      
      redirect_to user_dashboard_path, notice: 'Poster uploaded successfully and is now pending review.'
    else
      flash.now[:alert] = @poster.errors.full_messages.join('; ')
      render :new, status: :unprocessable_entity
    end
  rescue => e
    Rails.logger.error "Poster creation exception: #{e.message}\n#{e.backtrace.join("\n")}"
    flash.now[:alert] = "An unexpected server error occurred: #{e.message}"
    render :new, status: :internal_server_error
  end

  def show
    @poster = current_user.posters.find(params[:id])
  end

  private

  def poster_params
    params.require(:poster).permit(
      :image, :latitude, :longitude
    )
  end
end
