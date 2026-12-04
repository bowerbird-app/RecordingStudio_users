# frozen_string_literal: true

module RecordingStudioUser
  class AuthMailer < ActionMailer::Base
    extend AuthMail

    layout false
    default from: -> { RecordingStudioUser::AuthMailer.from_address }

    def registration_otp(challenge_id)
      code_mail(challenge_id, %w[registration confirmation])
    end

    def login_otp(challenge_id)
      code_mail(challenge_id, %w[login])
    end

    def sign_in_link(user_id, raw_token, link_id)
      user = find_user(user_id)
      link = SignInLink.find_by(id: link_id)
      return unless sign_in_link_sendable?(user, link, raw_token)

      self.class.in_locale(user) { sign_in_mail(user, raw_token) }
    end

    private

    def code_mail(challenge_id, purposes)
      challenge = self.class.sendable_challenge(challenge_id, purposes)
      return unless challenge

      self.class.in_locale(challenge.user) { deliver_code(challenge) }
    end

    def deliver_code(challenge)
      message = self.class.code_message(challenge)
      return unless message

      @body = message.fetch(:body)
      mail(to: challenge.user.email, subject: message.fetch(:title))
    end

    def sign_in_mail(user, raw_token)
      @body = I18n.t(
        "recording_studio_user.auth.sign_in_link.body",
        minutes: self.class.expiry_minutes,
        url: sign_in_url(raw_token)
      )
      mail(to: user.email, subject: I18n.t("recording_studio_user.auth.sign_in_link.title"))
    end

    def find_user(user_id)
      return if user_id.blank?

      RecordingStudioUser.config.user_class.find_by(id: user_id)
    end

    def sign_in_link_sendable?(user, link, raw_token)
      return false if user.blank? || raw_token.blank? || link.blank?
      return false unless link.user_id == user.id
      return false if link.consumed_at.present? || link.expires_at <= Time.current

      user.email.present?
    end

    def sign_in_url(token)
      RecordingStudioUser::Engine.routes.url_helpers.sign_in_link_url(
        **url_options,
        script_name: RecordingStudioUser.config.mount_path,
        sign_in_token: token
      )
    end

    def url_options
      routes = Rails.application.routes.default_url_options || {}
      mailer = Rails.application.config.action_mailer.default_url_options || {}
      routes.merge(mailer).symbolize_keys
    end
  end
end
