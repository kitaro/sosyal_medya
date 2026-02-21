module ApplicationCable
  class Connection < ActionCable::Connection::Base
    identified_by :current_user

    def connect
      self.current_user = find_verified_user
      logger.info "[ActionCable] Connected: user_id=#{current_user.id}"
    end

    private

    def find_verified_user
      session_uid = request.session[:user_id]
      cookie_uid = cookies.signed[:user_id]
      user_id = session_uid || cookie_uid

      logger.info "[ActionCable] Auth attempt: session=#{session_uid.inspect}, cookie=#{cookie_uid.inspect}"

      user = User.find_by(id: user_id)

      if user && user.account_status == 'active'
        user
      else
        logger.warn "[ActionCable] Rejected: user_id=#{user_id.inspect}"
        reject_unauthorized_connection
      end
    end
  end
end
