# config/initializers/oj.rb
# Use Oj for faster JSON serialization (2-5x speedup over default)

require "oj"

Oj.optimize_rails
