class SignupTrackingJob < ApplicationJob
  queue_as :default
  
  def perform
    Rails.logger.info "Starting signup tracking job..."
    
    # Process each active campaign that has field mappings configured
    Campaign.active.each do |campaign|
      next unless campaign.loops_ref_code_field.present?
      
      process_campaign_signups(campaign)
    end
    
    # Send notification emails for new signups and qualifications
    send_notification_emails
    
    Rails.logger.info "Signup tracking job completed"
  end
  
  private
  
  def process_campaign_signups(campaign)
    Rails.logger.info "Processing signups for campaign: #{campaign.name}"
    
    return unless ENV["WAREHOUSE_DB_URL"].present?
    
    begin
      # Query the base_loops.audience table for records with ref codes matching users
      ref_code_field = campaign.loops_ref_code_field
      qualified_field = campaign.loops_qualified_signup_field
      
      # Get all ref codes for users in our system for quick lookup
      user_ref_codes = User.pluck(:referral_code).to_set
      return if user_ref_codes.empty?
      
      # Establish warehouse connection and query external DB for sign-ups
      LoopsAudience.establish_warehouse_connection
      
      # Get all records where ref_code_field is set (not null/empty)
      audience_records = LoopsAudience.where.not("#{ref_code_field}": [nil, ""])
      
      # Process records in memory-efficient batches
      audience_records.find_in_batches(batch_size: 1000) do |batch|
        # Group batch by ref_code_field value
        grouped_records = batch.group_by { |record| record.send(ref_code_field) }
        
        # Process each ref code group
        grouped_records.each do |ref_code, records|
          next unless ref_code.present? && user_ref_codes.include?(ref_code)
          
          # Find the referrer once per ref code group
          referrer = User.find_by(referral_code: ref_code)
          next unless referrer
          
          # Process all records for this ref code
          records.each do |record|
            process_audience_record(record, campaign, ref_code_field, qualified_field, referrer)
          end
        end
      end
      
    rescue => e
      Rails.logger.error "Error processing campaign #{campaign.name}: #{e.message}"
      Rails.logger.error e.backtrace.join("\n")
    end
  end
  
  def process_audience_record(record, campaign, ref_code_field, qualified_field, referrer)
    ref_code = record.send(ref_code_field)
    return unless ref_code.present?
    
    # Get the email from the audience record
    email = record.email rescue nil
    return unless email.present?
    
    # Find or create the referred signup record
    referred_signup = ReferredSignUp.find_or_initialize_by(
      email: email,
      campaign: campaign,
      referrer: referrer
    )
    
    # Update loops_data with only the campaign-specific fields
    loops_data = {}
    
    # Store the ref code field value
    begin
      loops_data[ref_code_field] = record.send(ref_code_field)
    rescue => e
      Rails.logger.debug "Could not read ref code field #{ref_code_field}: #{e.message}"
    end
    
    # Store the qualified field value if configured
    if qualified_field.present?
      begin
        loops_data[qualified_field] = record.send(qualified_field)
      rescue => e
        Rails.logger.debug "Could not read qualified field #{qualified_field}: #{e.message}"
      end
    end
    
    # Store the progress field value if configured
    if campaign.qualification_progress_field.present?
      begin
        progress_value = record.send(campaign.qualification_progress_field)
        loops_data[campaign.qualification_progress_field] = progress_value
      rescue => e
        Rails.logger.debug "Could not read progress field #{campaign.qualification_progress_field}: #{e.message}"
      end
    end
    
    referred_signup.loops_data = loops_data
    
    # Track signup detection
    if referred_signup.signup_detected_at.nil?
      referred_signup.signup_detected_at = Time.current
      Rails.logger.info "New signup detected: #{email} for campaign #{campaign.name}"
    end
    
    # Track qualification if configured
    if qualified_field.present?
      qualified_value = record.send(qualified_field) rescue nil
      is_qualified = qualified_value.present? && qualified_value != false && qualified_value != 0
      
      if is_qualified && referred_signup.qualified_detected_at.nil?
        referred_signup.qualified_detected_at = Time.current
        Rails.logger.info "Signup qualified: #{email} for campaign #{campaign.name}"
      end
    end
    
    referred_signup.save! if referred_signup.changed?
    
    # Issue tickets for newly qualified signups
    if referred_signup.qualified_signup? && !referred_signup.tickets_issued?
      ReferralTicketService.issue_tickets_for_qualified_signup(referred_signup)
    end
  end
  
  def send_notification_emails
    Rails.logger.info "Sending notification emails..."
    
    # Group unnotified new signups by referrer and campaign
    new_signups_by_referrer = ReferredSignUp.unnotified_new_signups
                                            .includes(:referrer, :campaign)
                                            .group_by { |signup| [signup.referrer, signup.campaign] }
    
    new_signups_by_referrer.each do |(referrer, campaign), signups|
      begin
        ReferralMailer.new_signup_summary(referrer, signups).deliver_now
        
        # Mark as notified
        signups.each(&:mark_new_signup_notified!)
        
        Rails.logger.info "Sent new signup summary to #{referrer.email} for #{signups.count} signups"
      rescue => e
        Rails.logger.error "Failed to send new signup email to #{referrer.email}: #{e.message}"
      end
    end
    
    # Group unnotified qualified signups by referrer and campaign
    qualified_signups_by_referrer = ReferredSignUp.unnotified_qualified_signups
                                                  .includes(:referrer, :campaign)
                                                  .group_by { |signup| [signup.referrer, signup.campaign] }
    
    qualified_signups_by_referrer.each do |(referrer, campaign), signups|
      begin
        ReferralMailer.qualified_signup_summary(referrer, signups).deliver_now
        
        # Mark as notified
        signups.each(&:mark_qualified_signup_notified!)
        
        Rails.logger.info "Sent qualified signup summary to #{referrer.email} for #{signups.count} qualified signups"
      rescue => e
        Rails.logger.error "Failed to send qualified signup email to #{referrer.email}: #{e.message}"
      end
    end
  end
end
