Rails.application.config.middleware.use OmniAuth::Builder do
  provider :github, ENV['GITHUB_CLIENT_ID'], ENV['GITHUB_CLIENT_SECRET'],
    scope: 'user:email'
end

# Configure omniauth to handle CSRF protection
OmniAuth.config.allowed_request_methods = [:post, :get]
