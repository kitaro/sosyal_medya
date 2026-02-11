Rails.application.config.session_store :cookie_store,
  key: '_sosyal_medya_session',
  same_site: :lax,
  secure: Rails.env.production?,
  httponly: true