# frozen_string_literal: true

module RecordingStudioUser
  module OtpNotifications
    TYPE_OPTIONS = {
      category: :security,
      required_channels: %i[email],
      allowed_cadences: %i[individual],
      required_cadence: :individual,
      scope: :global,
      default_channels: %i[email],
      available_channels: %i[email]
    }.freeze

    module_function

    def register!
      return unless defined?(RecordingStudioNotifications)
      return if @registered

      RecordingStudioNotifications.register_notification_type(
        :sign_in_lockout,
        label_key: "recording_studio_user.otp.sign_in_lockout_label",
        **TYPE_OPTIONS
      )
      @registered = true
    end
  end
end
