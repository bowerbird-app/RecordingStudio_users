# frozen_string_literal: true

module RecordingStudioUser
  module Services
    # Password accounts re-enter the current password. A blank digest, a wrong
    # digest, and an active password pause all fail the same way.
    class ConfirmCurrentPassword
      def self.required?(user)
        user.respond_to?(:encrypted_password) && user.encrypted_password.present?
      end

      def self.call(user:, password:)
        new(user: user, password: password).call
      end

      def initialize(user:, password:)
        @user = user
        @password = password.to_s
      end

      def call
        return true unless self.class.required?(@user)

        accept_password?
      end

      private

      def accept_password?
        ok = @user.valid_password?(@password)
        locked = AccountLockout.locked?(@user, :password)
        AccountLockout.record_password_failure!(@user) if locked || !ok
        ok && !locked && @password.present?
      end
    end
  end
end
