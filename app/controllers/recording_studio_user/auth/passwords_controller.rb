# frozen_string_literal: true

module RecordingStudioUser
  module Auth
    class PasswordsController < Devise::PasswordsController
      include Rails.application.routes.mounted_helpers
      include RecordingStudio::ControllerLayout
      include RecordingStudioUser::AuthRoutesHelper
      include RecordingStudioUser::Auth::PendingEmail
      include RecordingStudioUser::Auth::ReturnPath
      include RecordingStudioUser::Auth::PasswordRateLimit
      include RecordingStudioUser::Auth::PersistentSignIn

      recording_studio_layout { RecordingStudioUser.configuration.layout }

      def create
        email = resource_params[:email]
        if password_attempt_allowed?(:reset, email)
          user = resource_class.find_for_database_authentication(email: email)
          return if redirect_otp_only_user_to_sign_in_code?(user)

          user.send_reset_password_instructions if user && password_reset_allowed?(user)
        end

        neutral_reset_response
      end

      def update
        super do |resource|
          next unless resource.errors.empty? && resource.persisted?

          Services::AccountLockout.reset_password!(resource)
          # Devise yields before it checks sign-in-after-reset and
          # active_for_authentication?. Always drop other browsers. A new
          # cookie is only for an account this request will sign in.
          RememberSignIn.invalidate!(resource)
          refresh_persistent_sign_in!(resource) if remember_after_password_reset?(resource)
        end
      end

      def respond_with(*resources, **options)
        location = options[:location]
        if popup_password_reset?(location, resources.first)
          render_auth_popup!(location)
        else
          super
        end
      end

      private

      def resource_class
        RecordingStudioUser.config.user_class
      end

      def remember_after_password_reset?(resource)
        resource_class.sign_in_after_reset_password && resource.active_for_authentication?
      end

      def password_reset_allowed?(user)
        return true unless user.registered_with_otp?

        user.encrypted_password.present?
      end

      def redirect_otp_only_user_to_sign_in_code?(user)
        return false unless otp_only_user_ready_for_sign_in_code?(user)

        email = user.email.to_s.strip.downcase
        return false unless login_code_issued?(email)

        remember_otp_only_password_setup!(email)
        redirect_to otp_session_verify_path,
                    notice: I18n.t("recording_studio_user.auth.sign_in_with_sent_code")
        true
      end

      def login_code_issued?(email)
        RecordingStudioUser.request_otp!(
          email: email,
          purpose: :login,
          request: request,
          session: session
        ).issued?
      end

      def remember_otp_only_password_setup!(email)
        store_pending_auth_email!(email)
        RecordingStudioUser::ReturnTo.remember(session, recording_studio_users.edit_password_profile_path)
      end

      def otp_only_user_ready_for_sign_in_code?(user)
        sign_in_codes_available? && passwordless_otp_account?(user) && active_confirmed_account?(user)
      end

      def sign_in_codes_available?
        RecordingStudioUser.config.otp_enabled? && RecordingStudioUser.config.otp_login_enabled?
      end

      def passwordless_otp_account?(user)
        user&.registered_with_otp? && user.encrypted_password.blank?
      end

      def active_confirmed_account?(user)
        return false unless user.confirmed? && user.active_for_authentication?
        return false if RecordingStudioUser::Services::AccountLockout.locked?(user, :otp)

        !(user.respond_to?(:access_locked?) && user.access_locked?)
      end

      # Same notice for a known address, an unknown address, a locked or
      # unconfirmed OTP-only account, and a request that is over the limit.
      # Devise.paranoid does not change it, and the response never says the
      # address was not found.
      def neutral_reset_response
        set_flash_message! :notice, :send_instructions
        redirect_to after_sending_reset_password_instructions_path_for(resource_name)
      end

      def popup_password_reset?(location, resource)
        location.present? &&
          RecordingStudioUser::ReturnTo.popup?(session) &&
          resource.respond_to?(:errors) &&
          resource.errors.empty? &&
          resource.respond_to?(:encrypted_password)
      end

      def after_resetting_password_path_for(resource)
        stored_auth_return_path(resource)
      end

      def after_sending_reset_password_instructions_path_for(_resource_name)
        auth_sign_in_path
      end
    end
  end
end
