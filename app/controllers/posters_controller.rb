class PostersController < ApplicationController
  before_action :require_login

  def index
    @posters = current_user.posters.order(created_at: :desc)
  end

  def new
    @poster = current_user.posters.build
  end

  def create
    # Force JSON on XHR
    request.format = :json if request.xhr?

    @poster = current_user.posters.build(poster_params)
    @poster.campaign ||= Campaign.active.current.first

    if @poster.save
      ProcessPosterJob.perform_later(@poster.id)
      render json: success_payload(@poster), status: :created
    else
      render json: error_payload(@poster), status: :unprocessable_entity
    end
  rescue StandardError => e
    Rails.logger.error("[Poster#create] #{e.class}: #{e.message}\n#{e.backtrace.join("\n")}")
    render json: { error: "Unexpected server error: #{e.message}", field_errors: {} },
           status: :internal_server_error
  end

  def show
    @poster = current_user.posters.find(params[:id])
  end

  private

  def poster_params
    params.require(:poster).permit(:image, :latitude, :longitude)
  end

  def success_payload(poster)
    {
      id: poster.id,
      status: poster.status,
      qr_code_url: poster.qr_code_url,
      redirect_url: user_dashboard_path
    }
  end

  def error_payload(poster)
    {
      error: poster.errors.full_messages.to_sentence,
      field_errors: poster.errors.to_hash
    }
  end
end
