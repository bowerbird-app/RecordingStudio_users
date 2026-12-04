# frozen_string_literal: true

module RecordingStudioUser
  module OtpNotifications
    LOCKOUT_KINDS = %i[otp password].freeze
    LOCKOUT_OPTIONS = {
      category: :security,
      scope: :global,
      required_channels: [:email],
      default_channels: [:email],
      available_channels: [:email],
      allowed_cadences: [:individual],
      required_cadence: :individual,
      params: [],
      sample_params: {}
    }.freeze

    module_function

    def register!
      return unless defined?(RecordingStudioNotifications)
      return if @registered

      LOCKOUT_KINDS.each { |kind| register_lockout!(kind) }
      @registered = true
    end

    def register_lockout!(kind)
      RecordingStudioNotifications.register_notification_type(
        :"sign_in_lockout_#{kind}",
        label_key: "recording_studio_user.auth.lockout.#{kind}.label",
        title_key: "recording_studio_user.auth.lockout.#{kind}.title",
        body_key: "recording_studio_user.auth.lockout.#{kind}.body",
        trigger_key: "recording_studio_user.auth.lockout.#{kind}.trigger",
        **LOCKOUT_OPTIONS
      )
    end
    private_class_method :register_lockout!
  end
end
