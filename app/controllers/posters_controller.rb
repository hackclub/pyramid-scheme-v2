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
    request.format = :json if request.xhr?
    @poster = current_user.posters.build(poster_params)
    @poster.campaign ||= Campaign.active.current.first

    if @poster.save
      ProcessPosterJob.perform_later(@poster.id)
      respond_to do |format|
        format.html { redirect_to user_dashboard_path,
                       notice: "Poster uploaded successfully and is now pending review." }
        format.json { render json: {
                        id:          @poster.id,
                        status:      @poster.status,
                        redirect_url: user_dashboard_path
                      }, status: :created }
      end
    else
      handle_errors(@poster.errors.full_messages.join("; "), :unprocessable_entity)
    end
  rescue => e
    Rails.logger.error "Poster creation exception: #{e.message}\n#{e.backtrace.join("\n")}"
    handle_errors("An unexpected server error occurred: #{e.message}",
                  :internal_server_error)
  end

  def show
    @poster = current_user.posters.find(params[:id])
  end

  private

  def poster_params
    params.require(:poster).permit(:image, :latitude, :longitude)
  end

  def handle_errors(message, status)
    respond_to do |format|
      format.html do
        flash.now[:alert] = message
        render :new, status: status
      end
      format.json { render json: { error: message }, status: status }
    end
  end
end
