class DashboardController < ApplicationController
  include ActionView::Helpers::DateHelper
  before_action :require_login

  def show
    @user = current_user
    @visits = current_user.visits.includes(:user).recent.limit(20)
    @visit_stats = calculate_visit_stats
    @next_prize = calculate_next_prize(@user.ticket_balance)
    
    # Campaign-specific data
    @campaigns_with_activity = current_user.campaigns_with_activity.includes(:poster_templates)
    @campaign_stats = calculate_campaign_stats
    
    # Referred sign-ups data
    @referred_sign_ups = current_user.referred_sign_ups
                                    .includes(:campaign)
                                    .order(created_at: :desc)
                                    .limit(10)
    @total_referred_signups = current_user.referred_sign_ups.count
    @qualified_signups = current_user.referred_sign_ups.with_qualified_signups.count
    @new_signups = current_user.referred_sign_ups.with_new_signups.count
    
    @all_prizes = Rails.cache.fetch("active_prizes_display", expires_in: 1.hour) do
      Prize.active.ordered_by_cost.includes(image_attachment: :blob).to_a
    end
  end

  def visit_data
    visits = current_user.visits.geocoded.recent.limit(100)

    data = visits.map do |visit|
      {
        id: visit.id,
        username: current_user.username,
        latitude: visit.latitude,
        longitude: visit.longitude,
        location: visit.location_display,
        device: visit.device_info,
        source: visit.source,
        created_at: visit.created_at.iso8601,
        time_ago: time_ago_in_words(visit.created_at)
      }
    end

    render json: data
  end

  def prizes
    @user = current_user
    @visit_stats = calculate_visit_stats
    @total_tickets = @user.ticket_balance
    @campaigns_with_activity = current_user.campaigns_with_activity
    @campaign_stats = calculate_campaign_stats
    
    # Get available prizes (global + user's campaign-specific)
    user_campaigns = current_user.campaigns_with_activity
    @all_prizes = Prize.active
                       .where(campaign: [nil] + user_campaigns.pluck(:id))
                       .ordered_by_cost
                       .includes(:campaign, image_attachment: :blob)
                       .to_a
    
    # Group prizes by campaign
    @global_prizes = @all_prizes.select { |prize| prize.campaign_id.nil? }
    @campaign_prizes = @all_prizes.select { |prize| prize.campaign_id.present? }
                                  .group_by(&:campaign)
    
    # Organize global prizes by affordability
    @affordable_prizes = @global_prizes.select { |prize| prize.cost <= @total_tickets }
    @almost_there_prizes = @global_prizes.select { |prize| prize.cost > @total_tickets && prize.cost <= @total_tickets + 10 }
    @dream_prizes = @global_prizes.select { |prize| prize.cost > @total_tickets + 10 }
    
    # Calculate summary stats
    @affordable_count = @affordable_prizes.count
    @total_prize_count = @all_prizes.count
    @next_affordable_prize = @almost_there_prizes.first || @dream_prizes.first
  end

  def custom_posters
    quantity = params[:quantity].to_i
    poster_template_id = params[:poster_template_id]
    
    unless PosterPdfGenerator.valid_quantity?(quantity)
      redirect_to user_dashboard_path, alert: PosterPdfGenerator.validation_message
      return
    end

    # Find poster template if specified
    poster_template = PosterTemplate.active.find_by(id: poster_template_id) if poster_template_id.present?
    
    # Determine the campaign. If a template is chosen, use its campaign.
    # Otherwise, fall back to the first active campaign.
    campaign = poster_template&.campaign || Campaign.active.current.first
    
    unless campaign
      redirect_to user_dashboard_path, alert: "No active campaign available to generate posters for."
      return
    end

    Rails.logger.info "=== PDF generation started for campaign: #{campaign.slug}, quantity: #{quantity} ==="
    
    begin
      generator = PosterPdfGenerator.new(current_user, poster_template: poster_template)
      # Pass the campaign to the generate method
      result = generator.generate(quantity, campaign: campaign)
      
      Rails.logger.info "=== PDF generation completed, sending #{result[:data].length} bytes ==="
      
      send_data result[:data],
                filename: result[:filename],
                type: "application/pdf",
                disposition: "inline"
    rescue => e
      Rails.logger.error "=== PDF generation failed: #{e.message} ==="
      Rails.logger.error e.backtrace.join("\n")
      redirect_to user_dashboard_path, alert: "Failed to generate PDF: #{e.message}"
    end
  end

  private

  def calculate_visit_stats
    visits = current_user.visits
    visits_this_week = visits.where("created_at > ?", 1.week.ago)

    # Use actual ticket balance from approved transactions
    total_tickets = current_user.ticket_balance
    tickets_this_week = current_user.ticket_transactions
                                    .approved
                                    .where("created_at > ?", 1.week.ago)
                                    .sum(:amount) || 0

    qr_visits = visits.qr_code.select(:ip_address, :user_agent).distinct
    link_visits = visits.link.select(:ip_address, :user_agent).distinct

    qr_visits_week = visits_this_week.qr_code.select(:ip_address, :user_agent).distinct
    link_visits_week = visits_this_week.link.select(:ip_address, :user_agent).distinct

    # Calculate campaign-specific click counts
    campaign_clicks = visits.joins(:campaign)
                           .group("campaigns.name")
                           .count

    {
      total_visits: visits.count,
      total_tickets: total_tickets,
      unique_visitors: visits.select(:ip_address, :user_agent).distinct.count,
      qr_visits: qr_visits.count,
      link_visits: link_visits.count,
      total_link_clicks: visits.count,
      campaign_clicks: campaign_clicks,
      visits_today: visits.where("created_at > ?", 1.day.ago).count,
      visits_this_week: visits_this_week.count,
      tickets_this_week: tickets_this_week,
      unique_visitors_this_week: visits_this_week.select(:ip_address, :user_agent).distinct.count,
      top_countries: visits.geocoded
                          .where.not(country_name: [ nil, "" ])
                          .group(:country_name)
                          .count
                          .sort_by(&:last)
                          .reverse
                          .first(5)
    }
  end

  def calculate_campaign_stats
    stats = {}
    
    current_user.campaigns_with_activity.each do |campaign|
      campaign_visits = current_user.visits.where(campaign: campaign)
      campaign_tickets = current_user.ticket_balance(campaign)
      campaign_posters = current_user.posters.where(campaign: campaign)
      
      stats[campaign.id] = {
        campaign: campaign,
        tickets_earned: campaign_tickets,
        visits_generated: campaign_visits.count,
        posters_created: campaign_posters.count,
        recent_activity: campaign_visits.where("created_at > ?", 1.week.ago).count
      }
    end
    
    stats
  end

  def calculate_next_prize(total_tickets)
    # Get active prizes ordered by cost
    prizes = Rails.cache.fetch("active_prizes_by_cost", expires_in: 1.hour) do
      Prize.active.ordered_by_cost.to_a
    end
    
    return default_prize_data if prizes.empty?

    # Find the next prize they can't afford yet
    next_prize = prizes.find { |prize| prize.cost > total_tickets }

    # If they can afford all prizes, show the most expensive one
    next_prize ||= prizes.last

    tickets_needed = [ next_prize.cost - total_tickets, 0 ].max
    progress_percent = if next_prize.cost > 0
                        [ (total_tickets.to_f / next_prize.cost * 100).round, 100 ].min
    else
                        100
    end

    {
      name: next_prize.name,
      cost: next_prize.cost,
      emoji: next_prize.emoji,
      image: next_prize.image.attached? ? next_prize.image_variants[:card] : nil,
      description: next_prize.description,
      country_restrictions: next_prize.country_restrictions,
      tickets_needed: tickets_needed,
      progress_percent: progress_percent
    }
  end
  
  private
  
  def default_prize_data
    {
      name: "Amazing Prizes",
      cost: 1,
      emoji: "🎁",
      image: nil,
      description: "Check back soon for exciting prizes!",
      country_restrictions: nil,
      tickets_needed: 0,
      progress_percent: 100
    }
  end
end
