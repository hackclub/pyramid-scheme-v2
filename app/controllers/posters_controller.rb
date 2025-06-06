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
  
  def check_location
    latitude = params[:latitude].to_f
    longitude = params[:longitude].to_f
    
    # Create a temporary poster to check distances
    temp_poster = Poster.new(latitude: latitude, longitude: longitude)
    
    nearby_approved = temp_poster.nearby_approved_posters
    nearby_pending = temp_poster.nearby_pending_posters
    
    render json: {
      nearby_approved: nearby_approved.map { |p| 
        { 
          id: p.id, 
          distance: temp_poster.distance_to(p).round(1),
          location: p.location_display,
          created_at: p.created_at.strftime("%B %d, %Y")
        } 
      },
      nearby_pending: nearby_pending.map { |p| 
        { 
          id: p.id, 
          distance: temp_poster.distance_to(p).round(1),
          location: p.location_display,
          created_at: p.created_at.strftime("%B %d, %Y")
        } 
      },
      too_close: nearby_approved.any?
    }
  end
  
  def create
    @poster = current_user.posters.build(poster_params)
    
    if @poster.save
      # Queue background job for processing
      ProcessPosterJob.perform_later(@poster.id)
      
      redirect_to @poster, notice: 'Poster uploaded successfully! It will be reviewed shortly.'
    else
      # Check for nearby posters to show in error message
      @nearby_approved = @poster.nearby_approved_posters if @poster.latitude.present? && @poster.longitude.present?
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
