namespace :stats do
  desc "Recalculate all user stats (followers, following, posts, likes, comments, reposts)"
  task recalculate: :environment do
    puts "Recalculating user stats..."
    count = 0
    User.find_each do |user|
      user.stat.recalculate!
      count += 1
      print "." if (count % 10).zero?
    end
    puts "\nDone! Recalculated stats for #{count} users."
  end
end
