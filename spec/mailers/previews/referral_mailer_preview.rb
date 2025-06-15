# Preview all emails at http://localhost:3000/rails/mailers/referral_mailer_mailer
class ReferralMailerPreview < ActionMailer::Preview

  # Preview this email at http://localhost:3000/rails/mailers/referral_mailer_mailer/new_signup_summary
  def new_signup_summary
    ReferralMailer.new_signup_summary
  end

  # Preview this email at http://localhost:3000/rails/mailers/referral_mailer_mailer/qualified_signup_summary
  def qualified_signup_summary
    ReferralMailer.qualified_signup_summary
  end

end
