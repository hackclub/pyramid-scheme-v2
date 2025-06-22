class AdminController < ApplicationController
  before_action :require_admin
  
  def index
    # Action Center Data - Pending tasks that need admin attention
    @pending_posters = Poster.pending.includes(:user).order(created_at: :asc)
    @pending_tickets = TicketTransaction.pending.includes(:user).order(created_at: :asc)
    
    # Quick Stats for Action Center
    @action_stats = {
      pending_posters_count: @pending_posters.count,
      pending_tickets_count: @pending_tickets.count,
      total_pending_actions: @pending_posters.count + @pending_tickets.count
    }
    
    # Program Health Overview
    @program_stats = {
      total_users: User.count,
      new_users_today: User.where('created_at > ?', 1.day.ago).count,
      new_users_this_week: User.where('created_at > ?', 1.week.ago).count,
      total_visits: Visit.count,
      visits_today: Visit.where('created_at > ?', 1.day.ago).count,
      visits_this_week: Visit.where('created_at > ?', 1.week.ago).count,
      conversion_rate: calculate_conversion_rate
    }
    
    # Recent Activity for monitoring
    @recent_users = User.order(created_at: :desc).limit(5)
    @recent_visits = Visit.includes(:user).order(created_at: :desc).limit(5)
  end

  def test
    render json: { 
      message: "Admin access working!",
      current_user: current_user.username,
      admin: current_user.admin?,
      session_user_id: session[:user_id]
    }
  end
  
  def raffle_stats
    @start_date = params[:start_date].present? ? Date.parse(params[:start_date]) : nil
    @end_date = params[:end_date].present? ? Date.parse(params[:end_date]) : nil
    @start_time = params[:start_time].present? ? params[:start_time] : nil
    @end_time = params[:end_time].present? ? params[:end_time] : nil
    
    @raffle_data = RaffleStatsService.new(@start_date, @end_date, @start_time, @end_time).generate_stats
    
    respond_to do |format|
      format.html
      format.csv do
        csv_data = generate_csv(@raffle_data)
        send_data csv_data, filename: "raffle_stats_#{Date.current}.csv", type: 'text/csv'
      end
      format.json do
        render json: @raffle_data
      end
    end
  end
  
  def posters
    @pending_posters = Poster.pending.includes(:user).order(created_at: :asc)
    @approved_posters = Poster.approved.includes(:user).order(updated_at: :desc).limit(20)
    @rejected_posters = Poster.rejected.includes(:user).order(updated_at: :desc).limit(20)
    @approved_posters_count = Poster.approved.count
    
    # Calculate poster history for each pending poster's user
    @user_poster_history = {}
    @pending_posters.each do |poster|
      user_id = poster.user.id
      next if @user_poster_history.key?(user_id)
      
      @user_poster_history[user_id] = {
        approved_count: Poster.where(user: poster.user, status: 'approved').count,
        rejected_count: Poster.where(user: poster.user, status: 'rejected').count
      }
    end
  end
  
  def approve_poster
    @poster = Poster.find(params[:id])
    @poster.approve!
    
    # Award tickets for approved poster
    TicketTransaction.create!(
      user: @poster.user,
      campaign: @poster.campaign,
      amount: 1,
      description: "Poster approved: #{@poster.id}",
      transaction_type: 'poster',
      status: 'approved'
    )
    
    redirect_to admin_posters_path, notice: "Poster approved and 1 ticket awarded!"
  end
  
  def reject_poster
    @poster = Poster.find(params[:id])
    @poster.reject!
    redirect_to admin_posters_path, notice: "Poster rejected."
  end
  
  def tickets
    @pending_transactions = TicketTransaction.pending.includes(:user).order(created_at: :asc)
    @recent_transactions = TicketTransaction.approved.includes(:user, :approved_by).order(updated_at: :desc).limit(50)
    @ticket_stats = {
      total_tickets_awarded: TicketTransaction.approved.sum(:amount),
      pending_value: TicketTransaction.pending.sum(:amount),
      transactions_today: TicketTransaction.where('created_at > ?', 1.day.ago).count
    }
  end
  
  def approve_ticket
    @transaction = TicketTransaction.find(params[:id])
    @transaction.update!(status: 'approved', approved_by: current_user)
    redirect_to admin_tickets_path, notice: "Ticket transaction approved!"
  end
  
  def reject_ticket
    @transaction = TicketTransaction.find(params[:id])
    @transaction.update!(status: 'rejected', approved_by: current_user)
    redirect_to admin_tickets_path, notice: "Ticket transaction rejected."
  end
  
  def users
    @users = User.includes(:visits, :posters, :ticket_transactions)
                 .order(created_at: :desc)
                 .limit(50)  # Simple pagination replacement
    @user_stats = {
      total_users: User.count,
      admin_users: User.where(admin: true).count,
      users_with_birthday: User.where.not(birthday: nil).count,
      users_under_18: User.where("birthday IS NOT NULL AND EXTRACT(year FROM age(birthday)) <= 18").count,
      active_users: User.joins(:visits).where('visits.created_at > ?', 1.week.ago).distinct.count
    }
  end
  
  def analytics
    @growth_data = calculate_growth_data
    @engagement_data = calculate_engagement_data
    @geographic_data = calculate_geographic_data
    @fraud_alerts = detect_potential_fraud
  end
  
  def referred_signups
    @referred_signups = ReferredSignUp.includes(:campaign, :referrer)
                                     .order(created_at: :desc)
                                     .limit(50)
    @signup_stats = {
      total_signups: ReferredSignUp.count,
      new_signups: ReferredSignUp.with_new_signups.count,
      qualified_signups: ReferredSignUp.with_qualified_signups.count,
      signups_today: ReferredSignUp.where('created_at > ?', 1.day.ago).count
    }
  end
  
  def prizes
    @prizes = Prize.ordered_by_position.includes(image_attachment: :blob)
    @prize_stats = {
      total_prizes: Prize.count,
      active_prizes: Prize.active.count,
      inactive_prizes: Prize.where(active: false).count
    }
  end
  
  def new_prize
    @prize = Prize.new
  end
  
  def create_prize
    @prize = Prize.new(prize_params)
    
    if @prize.save
      redirect_to admin_prizes_path, notice: "Prize created successfully!"
    else
      render :new_prize, status: :unprocessable_entity
    end
  end
  
  def edit_prize
    @prize = Prize.find(params[:id])
  end
  
  def update_prize
    @prize = Prize.find(params[:id])
    
    if @prize.update(prize_params)
      redirect_to admin_prizes_path, notice: "Prize updated successfully!"
    else
      render :edit_prize, status: :unprocessable_entity
    end
  end
  
  def toggle_prize
    @prize = Prize.find(params[:id])
    @prize.update!(active: !@prize.active)
    
    status_text = @prize.active? ? "activated" : "deactivated"
    redirect_to admin_prizes_path, notice: "Prize #{status_text} successfully!"
  end
  
  def destroy_prize
    @prize = Prize.find(params[:id])
    @prize.destroy!
    redirect_to admin_prizes_path, notice: "Prize deleted successfully!"
  end
  
  def user_posters
    @user = User.find(params[:user_id])
    @user_posters = @user.posters
                         .includes(:campaign, :user, image_attachment: :blob)
                         .order(
                           Arel.sql("CASE WHEN status = 'pending' THEN 0 ELSE 1 END"),
                           created_at: :desc
                         )
    
    # Pre-load all visit data for user's posters to avoid N+1 queries
    poster_qr_ids = @user_posters.pluck(:qr_id)
    visits_by_qr_id = Visit.where(qr_id: poster_qr_ids)
                          .group(:qr_id)
                          .group(:country_name)
                          .where.not(country_name: [nil, ''])
                          .count
    
    visit_counts_by_qr_id = Visit.where(qr_id: poster_qr_ids)
                                .group(:qr_id)
                                .count
    
    # Calculate nearby posters for each user poster (optimized to reduce N+1)
    nearby_posters_cache = {}
    
    @user_posters.each do |poster|
      if poster.latitude && poster.longitude
        # For now, do individual queries but log to see if data is being found
        nearby_poster_data = Poster.joins(:user)
                                   .joins("LEFT JOIN visits ON visits.qr_id = posters.qr_id")
                                   .where.not(id: poster.id)
                                   .where.not(latitude: nil, longitude: nil)
                                   .where(
                                     "ST_DWithin(location, ST_SetSRID(ST_MakePoint(?, ?), 4326)::geography, ?)",
                                     poster.longitude, poster.latitude, 80467 # 50 miles in meters
                                   )
                                   .group('posters.id, users.id')
                                   .select('posters.*, users.username, COUNT(visits.id) as visit_count')
                                   .limit(50)
        
        nearby_posters_list = nearby_poster_data.map do |nearby_poster|
          {
            id: nearby_poster.id,
            latitude: nearby_poster.latitude,
            longitude: nearby_poster.longitude,
            location: nearby_poster.location_display,
            username: nearby_poster.username,
            scan_count: nearby_poster.visit_count.to_i,
            created_at: nearby_poster.created_at,
            status: nearby_poster.status
          }
        end
        
        nearby_posters_cache[poster.id] = nearby_posters_list
        Rails.logger.info "Poster #{poster.qr_id}: Found #{nearby_posters_list.length} nearby posters: #{nearby_posters_list.map{|p| p[:id]}.join(', ')}" if Rails.env.development?
      else
        nearby_posters_cache[poster.id] = []
      end
    end
    
    # Calculate scan counts, countries, and nearby posters for each poster
    @poster_data = @user_posters.map do |poster|
      # Get scan count from pre-loaded data
      scan_count = visit_counts_by_qr_id[poster.qr_id] || 0
      
      # Get unique countries from pre-loaded data
      countries = visits_by_qr_id.keys
                                .select { |qr_id, country| qr_id == poster.qr_id }
                                .map { |qr_id, country| country }
                                .compact
                                .uniq
      
      # Validate data consistency
      Rails.logger.info "Poster #{poster.qr_id}: #{scan_count} scans, #{countries.length} countries: #{countries.join(', ')}" if Rails.env.development?
      
      # Get nearby posters from cache
      nearby_posters = nearby_posters_cache[poster.id] || []
      
      {
        poster: poster,
        unique_scans: scan_count,
        countries: countries.sort,
        nearby_posters: nearby_posters
      }
    end
  end
  
  def approve_user_poster
    @user = User.find(params[:user_id])
    @poster = @user.posters.find(params[:id])
    
    unless @poster.pending?
      redirect_to admin_user_posters_path(@user), alert: "Poster is not pending review"
      return
    end
    
    @poster.approve!
    
    # Award tickets for approved poster
    TicketTransaction.create!(
      user: @poster.user,
      campaign: @poster.campaign,
      amount: 1,
      description: "Poster approved: #{@poster.id}",
      transaction_type: 'poster',
      status: 'approved'
    )
    
    redirect_to admin_user_posters_path(@user), notice: "Poster approved successfully!"
  end
  
  def reject_user_poster
    @user = User.find(params[:user_id])
    @poster = @user.posters.find(params[:id])
    
    unless @poster.pending?
      redirect_to admin_user_posters_path(@user), alert: "Poster is not pending review"
      return
    end
    
    @poster.reject!
    redirect_to admin_user_posters_path(@user), notice: "Poster rejected successfully!"
  end
  
  def suggest_emoji
    name = params[:name]
    image_file = params[:image]
    
    # Validate required parameters
    unless name.present? && image_file.present?
      render json: { error: "Both name and image are required" }, status: 400
      return
    end
    
    # Get already used emojis
    used_emojis = Prize.pluck(:emoji).compact.uniq
    
    # Use AI to suggest emoji
    emoji_suggestion = EmojiSuggestionService.new(name: name, image_file: image_file, used_emojis: used_emojis).call
    
    render json: { emoji: emoji_suggestion }
  rescue => e
    Rails.logger.error "Emoji suggestion error: #{e.message}"
    render json: { error: "Unable to suggest emoji at this time" }, status: 500
  end



  private
  
  def calculate_conversion_rate
    total_visits = Visit.count
    return 0 if total_visits == 0
    
    unique_users_with_visits = Visit.joins(:user).distinct.count('users.id')
    total_users = User.count
    
    return 0 if total_users == 0
    ((unique_users_with_visits.to_f / total_visits) * 100).round(2)
  end
  
  def calculate_growth_data
    # Simple daily aggregation without external gems
    {
      daily_signups: User.where('created_at > ?', 7.days.ago)
                        .group("DATE(created_at)")
                        .count,
      daily_visits: Visit.where('created_at > ?', 7.days.ago)
                        .group("DATE(created_at)")
                        .count
    }
  end
  
  def calculate_engagement_data
    {
      avg_visits_per_user: (Visit.count.to_f / User.count).round(2),
      top_referrers: User.joins(:visits)
                        .group('users.id')
                        .order('COUNT(visits.id) DESC')
                        .limit(10)
                        .pluck(:username, 'COUNT(visits.id)'),
      visit_sources: Visit.group(:source).count
    }
  end
  
  def calculate_geographic_data
    Visit.where.not(country_name: nil)
         .group(:country_name)
         .order(Arel.sql('COUNT(*) DESC'))
         .limit(10)
         .count
  end
  
  def detect_potential_fraud
    alerts = []
    
    # Check for users with suspiciously high visit counts
    suspicious_user_data = User.joins(:visits)
                              .group('users.id')
                              .having('COUNT(visits.id) > ?', 50)
                              .pluck('users.id', 'COUNT(visits.id)')
    
    suspicious_user_data.each do |user_id, visit_count|
      user = User.find(user_id)
      alerts << {
        type: 'high_visits',
        user: user,
        message: "User has #{visit_count} visits - investigate for fraud"
      }
    end
    
    # Check for multiple accounts from same IP in short time
    duplicate_ips = Visit.where('created_at > ?', 1.day.ago)
                        .group(:ip_address)
                        .having('COUNT(DISTINCT referral_code) > ?', 3)
                        .count
    
    duplicate_ips.each do |ip, count|
      alerts << {
        type: 'duplicate_ip',
        ip: ip,
        message: "#{count} different referral codes visited from IP #{ip} today"
      }
    end
    
    alerts
  end
  

  


  private

  def generate_csv(data)
    require 'csv'
    
    CSV.generate(headers: true) do |csv|
      # Header row
      csv << [
        'Rank',
        'User ID',
        'Username', 
        'Current Age',
        'Raffle Tickets Earned',
        'Approved Posters',
        'Signups Referred',
        'Qualified Signups',
        'Unique Link Clicks',
        'Unique QR Scans'
      ]
      
      # Data rows
      data.each_with_index do |row, index|
        csv << [
          index + 1,
          row['user_id'],
          row['username'],
          row['current_age'],
          row['raffle_tickets_earned'],
          row['approved_posters_put_up'],
          row['sign_ups_referred'],
          row['qualified_sign_ups_referred'],
          row['unique_link_clicks'],
          row['unique_qr_scans']
        ]
      end
    end
  end

  def prize_params
    params.require(:prize).permit(:name, :description, :cost, :emoji, :country_restrictions, :active, :position, :image)
  end


end
