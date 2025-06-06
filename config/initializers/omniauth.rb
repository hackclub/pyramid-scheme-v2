# Disable OmniAuth's CSRF protection for development
OmniAuth.config.test_mode = false if Rails.env.development?

Rails.application.config.middleware.use OmniAuth::Builder do
  provider :github, ENV['GITHUB_CLIENT_ID'], ENV['GITHUB_CLIENT_SECRET'],
    scope: 'user:email',
    provider_ignores_state: Rails.env.development?
end

# Configure omniauth to handle CSRF protection
OmniAuth.config.allowed_request_methods = [:post, :get]
