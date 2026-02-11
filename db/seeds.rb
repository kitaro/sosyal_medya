# db/seeds.rb

# 1. Create Admin User
admin = User.find_or_create_by!(email: 'admin@example.com') do |u|
  u.username = 'admin'
  u.password = 'password123'
  u.password_confirmation = 'password123'
  u.email_verified = true
  u.is_admin = true
end
puts "✅ Admin: #{admin.username}"

# 2. Create System Categories
puts "\n🏷️  Creating system categories..."
system_categories = [
  { name: 'Genel', slug: 'genel', description: 'Genel paylaşımlar', color: '#6B7280', icon: '📌' },
  { name: 'Technology', slug: 'technology', description: 'All about tech', color: '#2196F3', icon: '💻' },
  { name: 'Sports', slug: 'sports', description: 'Sports and fitness', color: '#4CAF50', icon: '⚽' },
  { name: 'Art', slug: 'art', description: 'Creative arts', color: '#9C27B0', icon: '🎨' },
  { name: 'Music', slug: 'music', description: 'Music and sound', color: '#FF9800', icon: '🎵' },
  { name: 'Food', slug: 'food', description: 'Food and recipes', color: '#F44336', icon: '🍕' },
  { name: 'Travel', slug: 'travel', description: 'Travel and adventure', color: '#00BCD4', icon: '✈️' },
  { name: 'Photography', slug: 'photography', description: 'Photos and cameras', color: '#607D8B', icon: '📷' },
  { name: 'Gaming', slug: 'gaming', description: 'Video games', color: '#E91E63', icon: '🎮' },
  { name: 'Books', slug: 'books', description: 'Books and reading', color: '#795548', icon: '📚' },
  { name: 'Movies', slug: 'movies', description: 'Films and cinema', color: '#FF5722', icon: '🎬' }
]

system_categories.each do |cat_data|
  Category.find_or_create_by!(slug: cat_data[:slug]) do |c|
    c.assign_attributes(cat_data.merge(user_id: nil))
  end
end
puts "✅ System categories: #{Category.system.count}"

puts "\n✅ Seed complete!"
