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
    request.format = :json if request.xhr?        # ① force JSON for XHR
    @poster = current_user.posters.build(poster_params)
    @poster.campaign ||= Campaign.active.current.first

    if @poster.save
      ProcessPosterJob.perform_later(@poster.id)
      render json: { id: @poster.id,
                     status: @poster.status,
                     redirect_url: user_dashboard_path },
             status: :created
    else
      render json: { error: @poster.errors.full_messages.join("; ") },
             status: :unprocessable_entity
    end
  rescue => e
    Rails.logger.error e.full_message
    render json: { error: "Unexpected server error: #{e.message}" },
           status: :internal_server_error
  end

  def show
    @poster = current_user.posters.find(params[:id])
  end

  private

  def poster_params
    params.require(:poster).permit(:image, :latitude, :longitude)
  end
end
