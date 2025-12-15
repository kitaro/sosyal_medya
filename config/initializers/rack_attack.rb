# config/initializers/rack_attack.rb

require "rack/attack"

Rack::Attack.cache.store = ActiveSupport::Cache::RedisCacheStore.new(
  url: ENV.fetch("REDIS_URL", "redis://127.0.0.1:6379/1")
)

# ------------------------------------------------
# LIKE / UNLIKE rate limit
# ------------------------------------------------
Rack::Attack.throttle("likes/ip", limit: 10, period: 1.minute) do |req|
  if req.path.match?(%r{/api/v1/posts/\d+/(like|unlike)}) && req.post?
    req.ip
  end
end

# ------------------------------------------------
# FOLLOW / UNFOLLOW rate limit
# ------------------------------------------------
Rack::Attack.throttle("follow/ip", limit: 10, period: 1.minute) do |req|
  if req.path.match?(%r{/api/v1/users/\d+/(follow|unfollow)}) && req.post?
    req.ip
  end
end
