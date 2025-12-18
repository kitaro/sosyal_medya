class Api::V1::PostEventsController < ApplicationController
  before_action :authenticate_user!

  def create

    Rails.logger.info "🔥 POST EVENT GELDİ"
  Rails.logger.info params.inspect
  
    events = params.require(:events)

    # Strong params + payload limiti. Bir kullanıcı 100.000 event gönderirse DB’yi öldürür. 50 yeterli
    return head :bad_request if events.size > 50

    rows = events.map do |e|
      {
        user_id: current_user.id,
        post_id: e[:post_id],
        event_type: e[:event_type],
        duration_ms: e[:duration_ms],
        created_at: Time.current
      }
    end

    PostEvent.insert_all(rows)

    head :ok
  end
end
