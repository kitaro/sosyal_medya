class Api::V1::PostEventsController < ApplicationController
  before_action :authenticate_user!

  # POST /api/v1/post_events
  # Body: { post_ids: [1, 2, 3] }
  def create
    post_ids = Array(params[:post_ids]).map(&:to_i).uniq.select(&:positive?)
    return head :ok if post_ids.empty? || post_ids.size > 50

    # Son 24 saatte zaten görüntülenen postları filtrele
    already_viewed = PostEvent.where(
      user_id: current_user.id, post_id: post_ids, event_type: :view
    ).where('created_at > ?', 24.hours.ago).pluck(:post_id).to_set

    new_ids = post_ids.reject { |id| already_viewed.include?(id) }
    return head :ok if new_ids.empty?

    now = Time.current
    rows = new_ids.map do |pid|
      { user_id: current_user.id, post_id: pid, event_type: 0, created_at: now }
    end

    PostEvent.insert_all(rows)
    Post.where(id: new_ids).update_all('views_count = views_count + 1')

    head :ok
  end
end
