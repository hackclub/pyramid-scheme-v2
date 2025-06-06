class PostersController < ApplicationController
  before_action :require_login
  before_action :set_poster, only: [:show]
  
  def index
    @posters = current_user.posters.order(created_at: :desc)
  end
  
  def new
    @poster = current_user.posters.build
  end

  def new_queue
    @poster = current_user.posters.build
  end
  
  def create
    @poster = current_user.posters.build(poster_params)
    
    if @poster.save
      # Queue background job for processing
      ProcessPosterJob.perform_later(@poster)
      
      redirect_to @poster, notice: 'Poster uploaded successfully! It will be reviewed shortly.'
    else
      render :new, status: :unprocessable_entity
    end
  end
  
  def show
    # Show poster details and status
  end
  
  private
  
  def set_poster
    @poster = current_user.posters.find(params[:id])
  end
  
  def poster_params
    params.require(:poster).permit(:image, :latitude, :longitude)
  end
end
