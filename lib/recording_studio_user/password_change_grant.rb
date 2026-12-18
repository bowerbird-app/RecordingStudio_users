# frozen_string_literal: true

module RecordingStudioUser
  # Ten-minute proof that this user just verified a password-change code.
  class PasswordChangeGrant
    KEY = :password_change_grant
    TTL = 10.minutes

    def self.write(session, user_id:, challenge_id:)
      session[KEY] = {
        "user_id" => user_id,
        "challenge_id" => challenge_id,
        "expires_at" => TTL.from_now.iso8601
      }
    end

    def self.clear(session)
      session.delete(KEY)
    end

    def self.current(session, user_id:)
      raw = session[KEY]
      return unless raw.is_a?(Hash)

      grant = raw.stringify_keys
      return unless grant["user_id"].to_s == user_id.to_s
      return if expired?(grant)

      grant
    end

    def self.expired?(grant)
      Time.iso8601(grant["expires_at"].to_s) <= Time.current
    rescue ArgumentError
      true
    end
  end
end
