# frozen_string_literal: true

module RecordingStudioUser
  module Auth
    # Drop the stored remember token and write a fresh cookie for this
    # browser when persistent sign-in is on. Used after a password change,
    # a password reset that signs the account back in, and a completed
    # email change.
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
