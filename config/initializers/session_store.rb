# Configure session store for production
Rails.application.config.session_store :cookie_store,
  key: '_pyramid_scheme_session',
  same_site: :lax,
  secure: Rails.env.production?, # Only use secure cookies in production if HTTPS
  httponly: true
