module UserStatCountable
  extend ActiveSupport::Concern

  class_methods do
    # Bir kayıt oluşturulduğunda/silindiğinde ilgili kullanıcının istatistik sayacını günceller.
    #
    # Kullanım:
    #   counts_user_stat :likes_received_count              # post.user üzerinden
    #   counts_user_stat :reposts_received_count, via: :original_post  # original_post.user üzerinden
    #
    def counts_user_stat(column, via: :post)
      after_create do
        resolve_stat_owner(via)&.stat&.atomic_increment!(column)
      end

      after_destroy do
        resolve_stat_owner(via)&.stat&.atomic_decrement!(column)
      end
    end
  end

  private

  def resolve_stat_owner(via)
    case via
    when :post
      post&.user
    when :original_post
      Post.unscoped.find_by(id: original_post_id)&.user
    end
  end
end
