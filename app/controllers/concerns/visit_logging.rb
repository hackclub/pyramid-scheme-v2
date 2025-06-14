module VisitLogging
  extend ActiveSupport::Concern

  def log_visit_for_referral(referral_code, campaign, referrer = nil, async: false)
    # Find referrer if not provided
    referrer ||= User.find_by(referral_code: referral_code)
    
    if referrer.nil?
      Rails.logger.warn "Cannot log visit - no user found for referral code: #{referral_code}"
      return false
    end

    visit_params = build_visit_params(referral_code, campaign, referrer)
    
    if async
      # Use async job for regular referrals (allows for geocoding, etc.)
      CreateVisitJob.perform_later(
        referral_code,
        visit_params[:ip_address],
        visit_params[:user_agent],
        visit_params[:source],
        visit_params[:referring_url],
        visit_params[:qr_id],
        campaign&.id
      )
      Rails.logger.info "Enqueued async visit creation for referral_code: #{referral_code}"
      true
    else
      # Create synchronously for referring domains (simpler, faster redirect)
      create_visit_sync(visit_params)
    end
  end

  private

  def build_visit_params(referral_code, campaign, referrer)
    # Detect source: QR code vs link click
    qr_param = params[:qr]
    source = qr_param.present? ? 'qr_code' : 'link'
    
    # Extract QR ID from parameter
    qr_id = qr_param.present? && qr_param != '1' ? qr_param : nil
    
    # Get referring URL from the request
    referring_url = request.referer
    
    {
      referral_code: referral_code,
      user: referrer,
      ip_address: request.remote_ip,
      user_agent: request.user_agent,
      source: source,
      referring_url: referring_url,
      qr_id: qr_id,
      campaign: campaign
    }
  end

  def create_visit_sync(visit_params)
    Rails.logger.info "Creating visit with: referral_code=#{visit_params[:referral_code]}, user=#{visit_params[:user]&.username}, campaign=#{visit_params[:campaign]&.name}, ip=#{visit_params[:ip_address]}"
    
    visit = Visit.new(visit_params)
    
    if visit.save
      Rails.logger.info "Visit saved with ID: #{visit.id}"
      true
    else
      Rails.logger.error "Visit validation failed: #{visit.errors.full_messages.join(', ')}"
      false
    end
  rescue => e
    Rails.logger.error "Failed to create visit: #{e.message}"
    Rails.logger.error e.backtrace.join("\n")
    false
  end
end
