class Admin::CampaignsController < ApplicationController
  before_action :require_admin
  before_action :set_campaign, only: [:edit, :update, :toggle, :destroy]
  
  def index
    @campaigns = Campaign.ordered
  end
  
  def new
    @campaign = Campaign.new
    @available_field_names = LoopsAudience.available_field_names
  end
  
  def create
    @campaign = Campaign.new(campaign_params)
    
    if @campaign.save
      redirect_to admin_campaigns_path, notice: 'Campaign created successfully!'
    else
      @available_field_names = LoopsAudience.available_field_names
      render :new, status: :unprocessable_entity
    end
  end
  
  def edit
    @available_field_names = LoopsAudience.available_field_names
  end
  
  def update
    if @campaign.update(campaign_params)
      redirect_to admin_campaigns_path, notice: 'Campaign updated successfully!'
    else
      @available_field_names = LoopsAudience.available_field_names
      render :edit, status: :unprocessable_entity
    end
  end
  
  def toggle
    @campaign.update!(active: !@campaign.active)
    
    status = @campaign.active? ? 'activated' : 'deactivated'
    redirect_to admin_campaigns_path, notice: "Campaign #{status} successfully!"
  end
  
  def destroy
    @campaign.destroy!
    redirect_to admin_campaigns_path, notice: "Campaign deleted successfully!"
  end

  def reorder
    campaign_ids = params[:campaign_ids]
    if campaign_ids.present?
      Campaign.reorder_by_ids(campaign_ids)
      render json: { success: true }
    else
      render json: { success: false, error: 'No campaign IDs provided' }
    end
  end
  
  private
  
  def require_admin
    unless admin_user?
      redirect_to root_path, alert: "Access denied. Admin privileges required."
    end
  end
  
  def set_campaign
    @campaign = Campaign.find_by!(slug: params[:id])
  end
  
  def campaign_params
    params.require(:campaign).permit(:name, :slug, :redirect_url, :active, :start_date, :end_date, :share_text, :referring_domain, :loops_ref_code_field, :loops_qualified_signup_field, :qualification_progress_field, :default_qualification_text)
  end
end
