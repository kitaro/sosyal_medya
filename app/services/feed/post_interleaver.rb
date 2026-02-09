module Feed
  class PostInterleaver
    MAX_CONSECUTIVE = 2

    def self.call(posts)
      return posts if posts.size <= 1

      result = []
      skipped = []
      consecutive_count = 0

      posts.each do |post|
        if result.last&.user_id == post.user_id
          consecutive_count += 1
        else
          consecutive_count = 1
        end

        if consecutive_count > MAX_CONSECUTIVE
          skipped << post
        else
          result << post
        end
      end

      # Atlanan postları aralara serpistir
      skipped.each do |post|
        inserted = false
        result.each_with_index do |existing, idx|
          if existing.user_id != post.user_id &&
             (result[idx + 1].nil? || result[idx + 1].user_id != post.user_id)
            result.insert(idx + 1, post)
            inserted = true
            break
          end
        end
        result << post unless inserted
      end

      result
    end
  end
end
