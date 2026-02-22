class BlockService
  Result = Struct.new(:success?, :error, keyword_init: true)

  def self.block(blocker:, blocked:)
    return Result.new(success?: false, error: 'Cannot block yourself') if blocker == blocked

    ActiveRecord::Base.transaction do
      Block.create!(blocker: blocker, blocked: blocked)

      # Her iki yöndeki takibi kaldır
      blocker.followships_as_follower.where(followed_id: blocked.id).destroy_all
      blocker.followships_as_followed.where(follower_id: blocked.id).destroy_all
    end

    # Cache invalidation (transaction dışında)
    blocker.invalidate_blocked_ids_cache!
    blocked.invalidate_blocked_ids_cache!

    Result.new(success?: true)
  rescue ActiveRecord::RecordInvalid => e
    Result.new(success?: false, error: e.record.errors.full_messages.join(', '))
  end

  def self.unblock(blocker:, blocked:)
    block = blocker.blocks_as_blocker.find_by!(blocked: blocked)
    block.destroy!

    blocker.invalidate_blocked_ids_cache!
    blocked.invalidate_blocked_ids_cache!

    Result.new(success?: true)
  rescue ActiveRecord::RecordNotFound
    Result.new(success?: false, error: 'Block not found')
  end
end
