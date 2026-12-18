# frozen_string_literal: true

module RecordingStudioUser
  # The invite email is a sign-in link with the address filled in. No token.
  module InviteMail
    module_function

    def sendable?(user)
      return false if user.blank? || user.email.blank? || user.confirmed?
      return false unless user.respond_to?(:invited_at)

      user.invited_at.present?
    end

    def fill(mailer, user)
      copy = AuthMailCopy.invite(sign_in_url(mailer, user.email), app_name: mailer.class.app_name)
      mailer.send(:assign_copy, copy)
      mailer.instance_variable_set(:@button, I18n.t("recording_studio_user.invite.button"))
      mailer.mail(to: user.email, subject: copy.fetch(:heading))
    end

    def sign_in_url(mailer, email)
      options = mailer.send(:url_options)
      safe = AuthEmailPrefill.safe_email(email)
      options = options.merge(email: safe) if safe
      helpers = Rails.application.routes.url_helpers
      return helpers.new_user_session_url(**options) if helpers.respond_to?(:new_user_session_url)

      Engine.routes.url_helpers.sign_in_url(**options, script_name: RecordingStudioUser.config.mount_path)
    end
  end
end
