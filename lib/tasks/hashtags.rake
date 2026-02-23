namespace :hashtags do
  desc "Mevcut postlardaki hashtag'leri parse edip kaydet"
  task backfill: :environment do
    total = Post.count
    processed = 0
    created = 0

    puts "#{total} post taranıyor..."

    Post.find_each(batch_size: 500) do |post|
      names = Hashtag.extract_names(post.content)
      if names.any?
        hashtags = Hashtag.find_or_create_by_names(names)
        existing_ids = post.hashtag_ids
        hashtags.each do |hashtag|
          unless existing_ids.include?(hashtag.id)
            post.post_hashtags.create!(hashtag: hashtag)
            created += 1
          end
        end
      end

      processed += 1
      print "\r#{processed}/#{total} post işlendi, #{created} hashtag ilişkisi oluşturuldu" if (processed % 100).zero? || processed == total
    end

    puts "\nTamamlandı! #{processed} post tarandı, #{created} hashtag ilişkisi oluşturuldu."
  end
end
