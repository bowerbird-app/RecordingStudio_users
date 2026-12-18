# frozen_string_literal: true

module RecordingStudioUser
  # An invited person is an unconfirmed OTP user with invited_at set.
  # Sign-in can send them a code even when public registration is closed.
  module Invite
    module_function

    def otp_sign_in_enabled?
      RecordingStudioUser.config.otp_enabled? && RecordingStudioUser.config.otp_login_enabled?
    end

    def unconfirmed?(user)
      user.present? &&
        user.respond_to?(:invited_at) && user.invited_at.present? &&
        user.respond_to?(:registered_with_otp?) && user.registered_with_otp? &&
        !user.confirmed?
    end
  end
end
