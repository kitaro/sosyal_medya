# config/initializers/rack_attack.rb

require "rack/attack"

Rack::Attack.cache.store = ActiveSupport::Cache::RedisCacheStore.new(
  url: ENV.fetch("REDIS_URL", "redis://127.0.0.1:6379/1")
)

# ------------------------------------------------
# Genel API rate limit: 300 istek / dakika / IP
# SPA uygulaması tek sayfada 4-6 paralel istek atar,
# sayfa geçişleriyle dakikada kolayca 60'ı aşar.
# ------------------------------------------------
Rack::Attack.throttle("api/ip", limit: 300, period: 1.minute) do |req|
  req.ip if req.path.start_with?("/api/")
end

# ------------------------------------------------
# Login brute-force koruması: 5 deneme / dakika / IP
# ------------------------------------------------
Rack::Attack.throttle("login/ip", limit: 5, period: 1.minute) do |req|
  req.ip if req.path == "/api/v1/login" && req.post?
end

# ------------------------------------------------
# Kayit spam koruması: 10 kayit / saat / IP
# ------------------------------------------------
Rack::Attack.throttle("register/ip", limit: 10, period: 1.hour) do |req|
  req.ip if req.path == "/api/v1/users" && req.post?
end

# ------------------------------------------------
# Email/username kontrol: 10 / dakika / IP
# ------------------------------------------------
Rack::Attack.throttle("check/ip", limit: 10, period: 1.minute) do |req|
  req.ip if req.path.match?(%r{/api/v1/users/check_}) && req.get?
end

# ------------------------------------------------
# Post olusturma: 10 post / dakika / IP
# ------------------------------------------------
Rack::Attack.throttle("posts/ip", limit: 10, period: 1.minute) do |req|
  req.ip if req.path == "/api/v1/posts" && req.post?
end

# ------------------------------------------------
# Yorum olusturma: 15 yorum / dakika / IP
# ------------------------------------------------
Rack::Attack.throttle("comments/ip", limit: 15, period: 1.minute) do |req|
  req.ip if req.path.match?(%r{/api/v1/posts/\d+/comments}) && req.post?
end

# ------------------------------------------------
# Like / Unlike: 30 / dakika / IP
# ------------------------------------------------
Rack::Attack.throttle("likes/ip", limit: 30, period: 1.minute) do |req|
  req.ip if req.path.match?(%r{/api/v1/posts/\d+/like}) && (req.post? || req.delete?)
end

# ------------------------------------------------
# Follow / Unfollow: 20 / dakika / IP
# ------------------------------------------------
Rack::Attack.throttle("follow/ip", limit: 20, period: 1.minute) do |req|
  req.ip if req.path.match?(%r{/api/v1/users/\d+/follow}) && (req.post? || req.delete?)
end

# ------------------------------------------------
# Şifre sıfırlama: 3 / saat / IP
# ------------------------------------------------
Rack::Attack.throttle("forgot_password/ip", limit: 3, period: 1.hour) do |req|
  req.ip if req.path == "/api/v1/forgot_password" && req.post?
end

Rack::Attack.throttle("reset_password/ip", limit: 5, period: 1.hour) do |req|
  req.ip if req.path == "/api/v1/reset_password" && req.post?
end

# ------------------------------------------------
# Hesap güvenliği: 5 / saat / IP
# ------------------------------------------------
Rack::Attack.throttle("change_email/ip", limit: 5, period: 1.hour) do |req|
  req.ip if req.path == "/api/v1/account/change_email" && req.post?
end

Rack::Attack.throttle("change_password/ip", limit: 5, period: 1.hour) do |req|
  req.ip if req.path == "/api/v1/account/change_password" && req.post?
end

# ------------------------------------------------
# Doğrulama e-postası tekrar gönderme: 5 / saat / IP
# ------------------------------------------------
Rack::Attack.throttle("resend_verification/ip", limit: 5, period: 1.hour) do |req|
  req.ip if req.path == "/api/v1/resend_verification" && req.post?
end

# ------------------------------------------------
# Arama: 20 / dakika / IP
# ------------------------------------------------
Rack::Attack.throttle("search/ip", limit: 20, period: 1.minute) do |req|
  req.ip if req.path.start_with?("/api/v1/search") && req.get?
end

# ------------------------------------------------
# Mesaj gönderme: 30 / dakika / IP
# ------------------------------------------------
Rack::Attack.throttle("messages/ip", limit: 30, period: 1.minute) do |req|
  req.ip if req.path.match?(%r{/api/v1/conversations/\d+/messages}) && req.post?
end

# ------------------------------------------------
# Dosya yükleme: 20 / dakika / IP
# ------------------------------------------------
Rack::Attack.throttle("uploads/ip", limit: 20, period: 1.minute) do |req|
  req.ip if req.path == "/api/v1/uploads/images" && req.post?
end

# ------------------------------------------------
# İçerik/kullanıcı raporu: 10 / dakika / IP
# ------------------------------------------------
Rack::Attack.throttle("reports/ip", limit: 10, period: 1.minute) do |req|
  req.ip if req.path.match?(%r{/api/v1/(reports|link_reports)}) && req.post?
end

# ------------------------------------------------
# Email doğrulama: 10 / saat / IP
# ------------------------------------------------
Rack::Attack.throttle("verify_email/ip", limit: 10, period: 1.hour) do |req|
  req.ip if req.path == "/api/v1/verify_email" && req.post?
end

# ------------------------------------------------
# Throttle response: 429 Too Many Requests
# ------------------------------------------------
Rack::Attack.throttled_responder = lambda do |request|
  lang = request.env["HTTP_ACCEPT_LANGUAGE"]&.slice(0, 2)
  message = lang == "tr" ? "Çok fazla istek gönderdiniz, lütfen bekleyin" : "Too many requests, please wait"
  [
    429,
    { "Content-Type" => "application/json" },
    [{ error: message }.to_json]
  ]
end
