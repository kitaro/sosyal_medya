# db/seeds.rb

# Clean database (optional - be careful in production!)
puts "🗑️  Cleaning database..."
[
  UserLoginLog, Bookmark, Notification, Repost, Like, Comment,
  PostImage, PostMedium, PostCategory, Post, Category,
  UserToken, UserStat, UserPreference, UserProfile, Followship, User
].each(&:destroy_all)

puts "✅ Database cleaned!"

# Helper method for random content
def random_content
  [
    "Just finished an amazing project! 🚀",
    "Learning Ruby on Rails is so much fun!",
    "What a beautiful day today ☀️",
    "Can't believe how fast time flies...",
    "New blog post coming soon!",
    "Working on something exciting 💡",
    "Coffee + Code = Perfect combination ☕",
    "Weekend vibes! What are you up to?",
    "Excited about the future of tech!",
    "Remember to take breaks while coding!",
    "Just deployed my latest feature 🎉",
    "Reading a great book about software architecture",
    "Attending an amazing tech conference today",
    "Pair programming session was super productive!",
    "Open source contributions feel so rewarding",
    "Testing is not optional, it's essential!",
    "Clean code is not written by following a set of rules",
    "The best error message is the one that never shows up",
    "Debugging is twice as hard as writing the code",
    "Always code as if the person who ends up maintaining your code is a violent psychopath"
  ].sample
end

# 1. Create Admin User
puts "\n👑 Creating admin user..."
admin = User.create!(
  email: 'admin@example.com',
  username: 'admin',
  password: 'password123',
  password_confirmation: 'password123',
  email_verified: true,
  is_admin: true
)
admin.profile.update!(
  full_name: 'Admin User',
  bio: 'System Administrator',
  country: 'TR',
  city: 'Istanbul'
)
puts "✅ Admin created: #{admin.username}"

# 2. Create System Categories
puts "\n🏷️  Creating system categories..."
system_categories = [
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

categories = system_categories.map do |cat_data|
  Category.create!(cat_data.merge(user_id: nil))
end
puts "✅ Created #{categories.count} system categories"

# 3. Create Regular Users
puts "\n👥 Creating users..."
users = []

50.times do |i|
  user = User.create!(
    email: "user#{i+1}@example.com",
    username: "user#{i+1}",
    password: 'password123',
    password_confirmation: 'password123',
    email_verified: [true, true, true, false].sample # 75% verified
  )
  
  user.profile.update!(
    full_name: "User #{i+1}",
    bio: "I'm user number #{i+1}. #{['Developer', 'Designer', 'Writer', 'Photographer', 'Traveler', 'Foodie'].sample}",
    country: ['TR', 'US', 'GB', 'DE', 'FR', 'ES'].sample,
    city: ['Istanbul', 'New York', 'London', 'Berlin', 'Paris', 'Madrid'].sample
  )
  
  users << user
end

puts "✅ Created #{users.count} users"

# 4. Create User Categories (some users create their own categories)
puts "\n🏷️  Creating user categories..."
user_categories_count = 0

users.sample(10).each do |user|
  2.times do
    begin
      Category.create!(
        user: user,
        name: "#{user.username}'s #{['Favorites', 'Collection', 'Picks', 'Gems'].sample} #{SecureRandom.hex(2)}",
        slug: "#{user.username}-#{SecureRandom.hex(4)}",
        description: "Personal collection by #{user.username}",
        color: ['#FF5733', '#33FF57', '#3357FF', '#F033FF', '#33FFF0'].sample,
        is_public: [true, true, false].sample # 66% public
      )
      user_categories_count += 1
    rescue ActiveRecord::RecordInvalid => e
      puts "Skipped duplicate: #{e.message}"
      # Skip if duplicate
    end
  end
end

puts "✅ Created #{user_categories_count} user categories"

# 5. Create Followships
puts "\n🤝 Creating followships..."
followships_count = 0

users.each do |user|
  # Each user follows 5-15 random users
  users.sample(rand(5..15)).each do |followed_user|
    next if user == followed_user
    
    begin
      status = followed_user.preference.profile_visibility == 'private' ? 'pending' : 'accepted'
      
      Followship.create!(
        follower: user,
        followed: followed_user,
        status: status
      )
      followships_count += 1
    rescue ActiveRecord::RecordInvalid
      # Skip if already following
    end
  end
end

puts "✅ Created #{followships_count} followships"

# 6. Create Posts
puts "\n📝 Creating posts..."
posts = []

users.each do |user|
  # Each user creates 2-8 posts
  rand(2..8).times do
    post = user.posts.create!(
      content: random_content,
      primary_category: categories.sample,
      visibility: ['public', 'public', 'public', 'followers', 'private'].sample # 60% public
    )
    
    # Add additional categories (30% chance)
    if rand < 0.3
      post.post_categories.create!(category: categories.sample)
    end
    
    # Add images (40% chance)
    if rand < 0.4
      rand(1..3).times do |i|
        post.post_images.create!(
          image_url: "https://picsum.photos/800/600?random=#{rand(1000)}",
          position: i
        )
      end
    end
    
    # Add media (10% chance)
    if rand < 0.1
      media_type = ['video', 'link', 'poll'].sample
      
      case media_type
      when 'video'
        post.post_media.create!(
          media_type: 'video',
          media_url: 'https://example.com/video.mp4',
          media_data: {
            duration: rand(30..300),
            thumbnail: 'https://picsum.photos/400/300',
            resolution: '1080p'
          }
        )
      when 'link'
        post.post_media.create!(
          media_type: 'link',
          media_url: 'https://example.com/article',
          media_data: {
            title: 'Interesting Article',
            description: 'This is a very interesting article about technology',
            image: 'https://picsum.photos/400/300',
            domain: 'example.com'
          }
        )
      when 'poll'
        post.post_media.create!(
          media_type: 'poll',
          media_url: nil,
          media_data: {
            question: 'What is your favorite programming language?',
            options: [
              { id: 1, text: 'Ruby', votes: rand(10..50) },
              { id: 2, text: 'Python', votes: rand(10..50) },
              { id: 3, text: 'JavaScript', votes: rand(10..50) }
            ],
            ends_at: 7.days.from_now,
            multiple_choice: false
          }
        )
      end
    end
    
    posts << post
  end
end

puts "✅ Created #{posts.count} posts"

# 7. Create Likes
puts "\n❤️  Creating likes..."
likes_count = 0

posts.each do |post|
  # Each post gets 5-30 likes from random users
  users.sample(rand(5..30)).each do |user|
    next if user == post.user
    
    begin
      Like.create!(user: user, post: post)
      likes_count += 1
    rescue ActiveRecord::RecordInvalid
      # Skip if already liked
    end
  end
end

puts "✅ Created #{likes_count} likes"

# 8. Create Comments
puts "\n💬 Creating comments..."
comments = []

posts.each do |post|
  # Each post gets 2-10 comments
  users.sample(rand(2..10)).each do |user|
    comment = Comment.create!(
      user: user,
      post: post,
      content: [
        'Great post!',
        'Thanks for sharing!',
        'Very interesting 🤔',
        'I totally agree with this',
        'Amazing work! 🎉',
        'Keep it up!',
        'Love this!',
        'So cool!',
        'Impressive! 👏',
        'Well said!'
      ].sample
    )
    comments << comment
  end
end

puts "✅ Created #{comments.count} comments"

# 9. Create Reposts
puts "\n🔄 Creating reposts..."
reposts_count = 0

posts.sample(posts.count / 3).each do |post|
  # Some posts get reposted
  users.sample(rand(1..5)).each do |user|
    next if user == post.user
    
    begin
      Repost.create!(
        user: user,
        original_post: post,
        comment: rand < 0.5 ? nil : "This is awesome! #{['🔥', '💯', '👏', '🎉'].sample}"
      )
      reposts_count += 1
    rescue ActiveRecord::RecordInvalid
      # Skip if already reposted
    end
  end
end

puts "✅ Created #{reposts_count} reposts"

# 10. Create Bookmarks
puts "\n🔖 Creating bookmarks..."
bookmarks_count = 0

users.each do |user|
  # Each user bookmarks 3-10 posts
  posts.sample(rand(3..10)).each do |post|
    begin
      collection = rand < 0.3 ? ['Favorites', 'Read Later', 'Inspiration', 'Tutorials'].sample : nil
      
      Bookmark.create!(
        user: user,
        post: post,
        collection_name: collection,
        notes: rand < 0.2 ? 'Important for later' : nil
      )
      bookmarks_count += 1
    rescue ActiveRecord::RecordInvalid
      # Skip if already bookmarked
    end
  end
end

puts "✅ Created #{bookmarks_count} bookmarks"

# 11. Create Notifications
puts "\n🔔 Creating notifications..."
notifications_count = 0

# Like notifications
Like.limit(100).each do |like|
  next if like.user == like.post.user
  
  Notification.create!(
    recipient: like.post.user,
    actor: like.user,
    notifiable: like,
    notification_type: 'like',
    content: "#{like.user.username} liked your post",
    read_at: rand < 0.5 ? Time.current : nil # 50% read
  )
  notifications_count += 1
end

# Comment notifications
Comment.limit(100).each do |comment|
  next if comment.user == comment.post.user
  
  Notification.create!(
    recipient: comment.post.user,
    actor: comment.user,
    notifiable: comment,
    notification_type: 'comment',
    content: "#{comment.user.username} commented on your post",
    read_at: rand < 0.5 ? Time.current : nil
  )
  notifications_count += 1
end

# Follow notifications
Followship.where(status: 'accepted').limit(100).each do |followship|
  Notification.create!(
    recipient: followship.followed,
    actor: followship.follower,
    notifiable: followship,
    notification_type: 'follow',
    content: "#{followship.follower.username} started following you",
    read_at: rand < 0.5 ? Time.current : nil
  )
  notifications_count += 1
end

puts "✅ Created #{notifications_count} notifications"

# 12. Create Login Logs
puts "\n🔐 Creating login logs..."
login_logs_count = 0

users.each do |user|
  # Each user has 2-5 login logs
  rand(2..5).times do
    UserLoginLog.create!(
      user: user,
      ip_address: "#{rand(1..255)}.#{rand(1..255)}.#{rand(1..255)}.#{rand(1..255)}",
      user_agent: ['Mozilla/5.0 (Windows NT 10.0; Win64; x64)', 'Mozilla/5.0 (iPhone; CPU iPhone OS 14_0)', 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7)'].sample,
      device_type: ['desktop', 'mobile', 'tablet'].sample,
      browser: ['Chrome', 'Firefox', 'Safari'].sample,
      os: ['Windows', 'macOS', 'iOS', 'Android'].sample,
      country: ['TR', 'US', 'GB', 'DE'].sample,
      city: ['Istanbul', 'New York', 'London', 'Berlin'].sample,
      login_successful: true,
      created_at: rand(30.days.ago..Time.current)
    )
    login_logs_count += 1
  end
end

puts "✅ Created #{login_logs_count} login logs"

# 13. Recalculate all user stats
puts "\n📊 Recalculating user stats..."
UserStat.recalculate_all!
puts "✅ User stats recalculated!"

# Print Summary
puts "\n" + "="*50
puts "🎉 SEED DATA CREATED SUCCESSFULLY!"
puts "="*50
puts "\n📊 Summary:"
puts "  👑 Admins: 1"
puts "  👥 Users: #{User.count}"
puts "  🏷️  Categories: #{Category.count} (#{Category.system.count} system, #{Category.user_created.count} user)"
puts "  📝 Posts: #{Post.count}"
puts "  💬 Comments: #{Comment.count}"
puts "  ❤️  Likes: #{Like.count}"
puts "  🔄 Reposts: #{Repost.count}"
puts "  🔖 Bookmarks: #{Bookmark.count}"
puts "  🤝 Followships: #{Followship.count}"
puts "  🔔 Notifications: #{Notification.count}"
puts "  🔐 Login Logs: #{UserLoginLog.count}"
puts "\n🔑 Admin Credentials:"
puts "  Email: admin@example.com"
puts "  Password: password123"
puts "\n🔑 Regular User Credentials:"
puts "  Email: user1@example.com (or user2, user3, etc.)"
puts "  Password: password123"
puts "\n✅ You can now start testing the application!"
puts "="*50
