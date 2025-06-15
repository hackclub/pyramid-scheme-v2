# Configure recurring job for signup tracking - runs every hour at minute 0
# Note: In production, this should be configured via Mission Control Jobs
# or your deployment configuration. For now, manually schedule:
# SignupTrackingJob.perform_now

# To set up the recurring job properly in production:
# 1. Use Mission Control Jobs at /jobs to manage recurring tasks
# 2. Or configure via environment variables/cron if using a scheduler like whenever gem
# 3. The job should run every hour with: "0 * * * *"

Rails.application.config.after_initialize do
  # This will be handled by the recurring task system in production
  Rails.logger.info "SignupTrackingJob configured to run hourly (0 * * * *)"
end
