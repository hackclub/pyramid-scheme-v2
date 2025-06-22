class RaffleStatsService
  def initialize(start_date = nil, end_date = nil, start_time = nil, end_time = nil)
    @start_date = start_date
    @end_date = end_date
    @start_time = start_time
    @end_time = end_time
  end
  
  def generate_stats
    query = build_base_query
    query = apply_date_filters(query) if @start_date || @end_date
    
    ActiveRecord::Base.connection.execute(query).to_a
  end
  
  private
  
  def build_base_query
    <<~SQL
      SELECT
          u.id as user_id,
          u.username,
          EXTRACT(YEAR FROM AGE(CURRENT_DATE, u.birthday)) as current_age,
          COALESCE(approved_posters.count, 0) as approved_posters_put_up,
          COALESCE(sign_ups.count, 0) as sign_ups_referred,
          COALESCE(qualified_signups.count, 0) as qualified_sign_ups_referred,
          COALESCE(link_clicks.count, 0) as unique_link_clicks,
          COALESCE(qr_scans.count, 0) as unique_qr_scans,
          (COALESCE(approved_posters.count, 0) + (COALESCE(qualified_signups.count, 0) * 3)) as raffle_tickets_earned
      FROM users u
      LEFT JOIN (
      SELECT
      user_id,
      COUNT(*) as count
      FROM posters
      WHERE status = 'approved'
      #{date_filter_clause('updated_at')}
      GROUP BY user_id
      ) approved_posters ON u.id = approved_posters.user_id
      LEFT JOIN (
          SELECT
              referrer_id,
              COUNT(*) as count
          FROM referred_sign_ups
          WHERE signup_detected_at IS NOT NULL
          #{date_filter_clause('signup_detected_at')}
          GROUP BY referrer_id
      ) sign_ups ON u.id = sign_ups.referrer_id
      LEFT JOIN (
          SELECT
              referrer_id,
              COUNT(*) as count
          FROM referred_sign_ups
          WHERE qualified_detected_at IS NOT NULL
          #{date_filter_clause('qualified_detected_at')}
          GROUP BY referrer_id
      ) qualified_signups ON u.id = qualified_signups.referrer_id
      LEFT JOIN (
          SELECT
              referral_code,
              COUNT(DISTINCT ip_address) as count
          FROM visits
          WHERE source = 'link'
          #{date_filter_clause('created_at')}
          GROUP BY referral_code
      ) link_clicks ON u.referral_code = link_clicks.referral_code
      LEFT JOIN (
          SELECT
              referral_code,
              COUNT(DISTINCT ip_address) as count
          FROM visits
          WHERE source = 'qr_code'
          #{date_filter_clause('created_at')}
          GROUP BY referral_code
      ) qr_scans ON u.referral_code = qr_scans.referral_code
      WHERE u.birthday IS NOT NULL
          AND u.birthday >= '2006-06-23'  -- 18 and under before June 23, 2025
          AND (approved_posters.count > 0 OR qualified_signups.count > 0)  -- Only users with tickets
      ORDER BY raffle_tickets_earned DESC, u.username;
    SQL
  end
  
  def apply_date_filters(query)
    # The date filters are already applied in the subqueries via date_filter_clause
    query
  end
  
  def date_filter_clause(date_column)
    return "" unless @start_date || @end_date || @start_time || @end_time
    
    conditions = []
    
    # Handle datetime filtering with time constraints in America/New_York timezone
    if @start_date && @start_time
      start_datetime = convert_to_ny_timezone(@start_date, @start_time)
      conditions << "#{date_column} >= '#{start_datetime}'"
    elsif @start_date
      start_time = @start_time || '00:00:00'
      start_datetime = convert_to_ny_timezone(@start_date, start_time)
      conditions << "#{date_column} >= '#{start_datetime}'"
    elsif @start_time
      # If only start_time is provided without date, filter by time of day in NY timezone
      conditions << "EXTRACT(HOUR FROM (#{date_column} AT TIME ZONE 'UTC' AT TIME ZONE 'America/New_York')) * 60 + EXTRACT(MINUTE FROM (#{date_column} AT TIME ZONE 'UTC' AT TIME ZONE 'America/New_York')) >= #{time_to_minutes(@start_time)}"
    end
    
    if @end_date && @end_time
      end_datetime = convert_to_ny_timezone(@end_date, @end_time)
      conditions << "#{date_column} <= '#{end_datetime}'"
    elsif @end_date
      end_time = @end_time || '23:59:59'
      end_datetime = convert_to_ny_timezone(@end_date, end_time)
      conditions << "#{date_column} <= '#{end_datetime}'"
    elsif @end_time
      # If only end_time is provided without date, filter by time of day in NY timezone
      conditions << "EXTRACT(HOUR FROM (#{date_column} AT TIME ZONE 'UTC' AT TIME ZONE 'America/New_York')) * 60 + EXTRACT(MINUTE FROM (#{date_column} AT TIME ZONE 'UTC' AT TIME ZONE 'America/New_York')) <= #{time_to_minutes(@end_time)}"
    end
    
    return "" if conditions.empty?
    
    "AND (#{conditions.join(' AND ')})"
  end
  
  def time_to_minutes(time_string)
    return 0 unless time_string
    hour, minute = time_string.split(':').map(&:to_i)
    hour * 60 + minute
  end
  
  def convert_to_ny_timezone(date, time)
    # Parse the date and time as if it's in NY timezone, then convert to UTC for database
    ny_timezone = TZInfo::Timezone.get('America/New_York')
    
    # Parse the date and time string
    datetime_str = "#{date} #{time}"
    parsed_time = Time.parse(datetime_str)
    
    # Create a time in the NY timezone
    ny_time = ny_timezone.local_time(
      parsed_time.year,
      parsed_time.month, 
      parsed_time.day,
      parsed_time.hour,
      parsed_time.min,
      parsed_time.sec
    )
    
    # Convert to UTC for database storage
    ny_time.utc.strftime('%Y-%m-%d %H:%M:%S')
  rescue => e
    Rails.logger.warn "Timezone conversion failed for #{date} #{time}: #{e.message}"
    # Fallback - assume it's already in the correct timezone
    "#{date} #{time}"
  end
end
