# frozen_string_literal: true

module RecordingStudioUser
  class AuthMailer < ActionMailer::Base
    extend AuthMail

    layout "recording_studio_user/auth_mailer"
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
      copy = self.class.code_copy(challenge)
      return unless copy

      assign_copy(copy)
      mail(to: challenge.user.email, subject: copy.fetch(:title))
    end

    def sign_in_mail(user, raw_token)
      assign_copy(sign_in_copy(sign_in_url(raw_token)))
      @button = I18n.t("recording_studio_user.auth.sign_in_link.button")
      mail(to: user.email, subject: I18n.t("recording_studio_user.auth.sign_in_link.title"))
    end

    def sign_in_copy(url)
      intro = I18n.t("recording_studio_user.auth.sign_in_link.intro")
      expiry = I18n.t("recording_studio_user.auth.sign_in_link.expires_in_minutes", minutes: self.class.expiry_minutes)
      unrequested = I18n.t("recording_studio_user.otp.unrequested")
      {
        intro: intro,
        expiry: expiry,
        unrequested: unrequested,
        url: url,
        body: [intro, url, expiry, unrequested].join("\n\n")
      }
    end

    def assign_copy(copy)
      copy.each { |key, value| instance_variable_set("@#{key}", value) }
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
