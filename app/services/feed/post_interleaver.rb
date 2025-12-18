module Feed
  class PostInterleaver
    MAX_IN_ROW = 2

    def self.call(posts)
      result = []
      counts = Hash.new(0)

      posts.each do |post|
        user_id = post.user_id

        if result.last&.user_id == user_id &&
           counts[user_id] >= MAX_IN_ROW
          next
        end

        counts[user_id] += 1
        result << post
      end

      result
    end
  end
end