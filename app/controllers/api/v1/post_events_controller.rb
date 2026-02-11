class Api::V1::PostEventsController < ApplicationController
  before_action :authenticate_user!

  ALLOWED_EVENT_TYPES = %w[view read impression scroll_past].freeze

  def create
    events = params.require(:events)

    return head :bad_request if events.size > 50

    rows = events.filter_map do |e|
      next unless e[:post_id].to_i > 0
      next unless ALLOWED_EVENT_TYPES.include?(e[:event_type])

      {
        user_id: current_user.id,
        post_id: e[:post_id].to_i,
        event_type: e[:event_type],
        duration_ms: [e[:duration_ms].to_i, 0].max,
        created_at: Time.current
      }
    end

    PostEvent.insert_all(rows) if rows.any?

    head :ok
  end
end
