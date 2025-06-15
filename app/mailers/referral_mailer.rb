class ReferralMailer < ApplicationMailer
  
  def new_signup_summary(user, referred_sign_ups)
    @user = user
    @referred_sign_ups = referred_sign_ups
    
    # Create overview grouped by campaign
    @new_signups_overview = build_signups_overview(referred_sign_ups)
    
    Rails.logger.info "Sending new signup summary to #{@user.email} for #{@referred_sign_ups.count} signups"
    Rails.logger.debug "New signups overview: #{@new_signups_overview}"
    
    # Note: the "to" address is required by Action Mailer
    # but is overwritten by the email provided in the view
    mail(to: @user.email)
  end

  def qualified_signup_summary(user, referred_sign_ups)
    @user = user
    @referred_sign_ups = referred_sign_ups
    @campaign = referred_sign_ups.first&.campaign
    
    Rails.logger.info "Sending qualified signup summary to #{@user.email} for #{@referred_sign_ups.count} qualified signups"
    
    # Note: the "to" address is required by Action Mailer
    # but is overwritten by the email provided in the view
    mail(to: @user.email)
  end
  
  private
  
  def build_signups_overview(referred_sign_ups)
    # Group sign-ups by campaign
    campaigns_with_signups = referred_sign_ups.group_by(&:campaign)
    
    overview_lines = []
    
    campaigns_with_signups.each do |campaign, signups|
      # Add campaign header
      overview_lines << "#{campaign.name.downcase}:"
      overview_lines << ""
      
      # Add each sign-up with bullet point
      signups.each do |signup|
        overview_lines << "- #{signup.email_for_display}"
      end
      
      # Add empty line between campaigns (except for the last one)
      overview_lines << "" unless campaign == campaigns_with_signups.keys.last
    end
    
    overview_lines.join("\n")
  end
end
