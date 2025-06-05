unless ENV['MISSION_CONTROL_USERNAME'] && ENV['MISSION_CONTROL_PASSWORD']
  raise "MISSION_CONTROL_USERNAME and MISSION_CONTROL_PASSWORD environment variables must be set"
end

Rails.application.credentials.mission_control ||= {}
Rails.application.credentials.mission_control[:http_basic_auth_user] = ENV['MISSION_CONTROL_USERNAME']
Rails.application.credentials.mission_control[:http_basic_auth_password] = ENV['MISSION_CONTROL_PASSWORD']
