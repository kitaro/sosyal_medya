class Api::V1::LinkClicksController < ApplicationController
  before_action :authenticate_user!

  # POST /api/v1/link_clicks
  # Body: { post_id: 123, url: "https://..." }
  def create
    post_id = params[:post_id].to_i
    url = params[:url].to_s.strip
    return head :ok if post_id <= 0 || url.blank?

    # 24 saat dedup: aynı user + post + url
    already_clicked = LinkClick.where(
      user_id: current_user.id, post_id: post_id, url: url
    ).where('created_at > ?', 24.hours.ago).exists?

    return head :ok if already_clicked

    LinkClick.create!(
      user_id: current_user.id,
      post_id: post_id,
      url: url,
      created_at: Time.current
    )

    head :ok
  end
end
