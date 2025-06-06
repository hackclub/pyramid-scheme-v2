# Configure session store
Rails.application.config.session_store :cookie_store,
  key: '_pyramid_scheme_session',
  same_site: Rails.env.production? ? :none : :lax,  # :none for production OAuth, :lax for development
  secure: Rails.env.production?, # Only use secure cookies in production if HTTPS
  httponly: true
