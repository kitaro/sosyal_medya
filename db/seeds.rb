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
  { name: 'General', slug: 'genel', description: 'General posts', color: '#6B7280', icon: '📌',
    name_translations: { 'tr' => 'Genel', 'en' => 'General' },
    description_translations: { 'tr' => 'Genel paylaşımlar', 'en' => 'General posts' } },
  { name: 'Technology', slug: 'technology', description: 'All about tech', color: '#2196F3', icon: '💻',
    name_translations: { 'tr' => 'Teknoloji', 'en' => 'Technology' },
    description_translations: { 'tr' => 'Teknoloji hakkında her şey', 'en' => 'All about tech' } },
  { name: 'Sports', slug: 'sports', description: 'Sports and fitness', color: '#4CAF50', icon: '⚽',
    name_translations: { 'tr' => 'Spor', 'en' => 'Sports' },
    description_translations: { 'tr' => 'Spor ve fitness', 'en' => 'Sports and fitness' } },
  { name: 'Art', slug: 'art', description: 'Creative arts', color: '#9C27B0', icon: '🎨',
    name_translations: { 'tr' => 'Sanat', 'en' => 'Art' },
    description_translations: { 'tr' => 'Yaratıcı sanatlar', 'en' => 'Creative arts' } },
  { name: 'Music', slug: 'music', description: 'Music and sound', color: '#FF9800', icon: '🎵',
    name_translations: { 'tr' => 'Müzik', 'en' => 'Music' },
    description_translations: { 'tr' => 'Müzik ve ses', 'en' => 'Music and sound' } },
  { name: 'Food', slug: 'food', description: 'Food and recipes', color: '#F44336', icon: '🍕',
    name_translations: { 'tr' => 'Yemek', 'en' => 'Food' },
    description_translations: { 'tr' => 'Yemek ve tarifler', 'en' => 'Food and recipes' } },
  { name: 'Travel', slug: 'travel', description: 'Travel and adventure', color: '#00BCD4', icon: '✈️',
    name_translations: { 'tr' => 'Seyahat', 'en' => 'Travel' },
    description_translations: { 'tr' => 'Seyahat ve macera', 'en' => 'Travel and adventure' } },
  { name: 'Photography', slug: 'photography', description: 'Photos and cameras', color: '#607D8B', icon: '📷',
    name_translations: { 'tr' => 'Fotoğrafçılık', 'en' => 'Photography' },
    description_translations: { 'tr' => 'Fotoğraf ve kameralar', 'en' => 'Photos and cameras' } },
  { name: 'Gaming', slug: 'gaming', description: 'Video games', color: '#E91E63', icon: '🎮',
    name_translations: { 'tr' => 'Oyun', 'en' => 'Gaming' },
    description_translations: { 'tr' => 'Video oyunları', 'en' => 'Video games' } },
  { name: 'Books', slug: 'books', description: 'Books and reading', color: '#795548', icon: '📚',
    name_translations: { 'tr' => 'Kitaplar', 'en' => 'Books' },
    description_translations: { 'tr' => 'Kitaplar ve okuma', 'en' => 'Books and reading' } },
  { name: 'Movies', slug: 'movies', description: 'Films and cinema', color: '#FF5722', icon: '🎬',
    name_translations: { 'tr' => 'Filmler', 'en' => 'Movies' },
    description_translations: { 'tr' => 'Film ve sinema', 'en' => 'Films and cinema' } }
]

system_categories.each do |cat_data|
  cat = Category.find_or_create_by!(slug: cat_data[:slug]) do |c|
    c.assign_attributes(cat_data.merge(user_id: nil))
  end
  # Mevcut kategorilere çevirileri güncelle
  cat.update!(
    name_translations: cat_data[:name_translations],
    description_translations: cat_data[:description_translations]
  ) if cat.name_translations.blank?
end
puts "✅ System categories: #{Category.system.count}"

puts "\n✅ Seed complete!"
