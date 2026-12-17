# frozen_string_literal: true

module RecordingStudioUser
  # Publishes email.changed.recording_studio_user after the update commits,
  # then tells the previous address.
  module EmailChanged
    EVENT = "email.changed.recording_studio_user"

    module_function

    def publish!(user:, previous_email:)
      payload = payload_for(user, previous_email)
      ActiveRecord.after_all_transactions_commit { deliver!(payload) }
    end

    def payload_for(user, previous_email)
      { user_id: user.id, previous_email: previous_email, email: user.email }
    end

    def deliver!(payload)
      ActiveSupport::Notifications.instrument(EVENT, payload)
      deliver_notice!(payload[:user_id], payload[:previous_email])
    end

    def deliver_notice!(user_id, previous_email)
      AuthMailer.deliver(AuthMailer.email_changed(user_id, previous_email))
    rescue StandardError => e
      Rails.logger.error("RecordingStudioUser email changed notice failed: #{e.class}")
    end
  end
end
