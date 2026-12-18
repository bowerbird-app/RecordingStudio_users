# frozen_string_literal: true

module RecordingStudioUser
  # Publishes password.changed.recording_studio_user after the update commits,
  # then tells the account address.
  module PasswordChanged
    EVENT = "password.changed.recording_studio_user"

    module_function

    def publish!(user:, action:)
      payload = { user_id: user.id, action: action }
      ActiveRecord.after_all_transactions_commit { deliver!(payload) }
    end

    def deliver!(payload)
      ActiveSupport::Notifications.instrument(EVENT, payload)
      deliver_notice!(payload[:user_id], payload[:action])
    end

    def deliver_notice!(user_id, action)
      AuthMailer.deliver(AuthMailer.password_changed(user_id, action))
    rescue StandardError => e
      Rails.logger.error("RecordingStudioUser password changed notice failed: #{e.class}")
    end
  end
end
