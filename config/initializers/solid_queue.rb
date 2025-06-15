# Configure recurring job for signup tracking
SolidQueue::RecurringTask.create_or_find_by(
  key: "signup_tracking",
  schedule: "0 * * * *", # Every hour at minute 0
  class_name: "SignupTrackingJob"
) if Rails.env.production?

# In development, you can manually run the job:
# SignupTrackingJob.perform_later
