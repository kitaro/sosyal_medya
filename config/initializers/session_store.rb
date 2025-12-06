Rails.application.config.session_store :cookie_store,
  key: '_sosyal_medya_session',
  same_site: :lax,   # local development için lax veya nil
  secure: false       # HTTPS yoksa false, prod’da true