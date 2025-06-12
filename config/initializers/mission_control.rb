Rails.application.configure do
  # Configure Mission Control Jobs authentication
  MissionControl::Jobs.base_controller_class = "AdminController"
  MissionControl::Jobs.http_basic_auth_enabled = false
end
