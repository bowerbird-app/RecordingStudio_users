# frozen_string_literal: true

module RecordingStudioUser
  module Auth
    # After a password change or reset, drop the stored remember token and
    # write a fresh cookie for this browser when persistent sign-in is on.
    module PersistentSignIn
      extend ActiveSupport::Concern

      include Devise::Controllers::Rememberable

      private

      def refresh_persistent_sign_in!(user)
        RememberSignIn.invalidate!(user)
        RememberSignIn.apply!(user)
        return unless user.respond_to?(:remember_me) && user.remember_me

        remember_me(user)
      end
    end
  end
end
