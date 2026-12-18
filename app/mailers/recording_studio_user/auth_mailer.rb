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

    def email_change_otp(challenge_id)
      code_mail(challenge_id, %w[email_change])
    end

    def password_change_otp(challenge_id)
      code_mail(challenge_id, %w[password_change])
    end

    def password_changed(user_id, action)
      user = find_user(user_id)
      return unless self.class.password_changed_sendable?(user)

      self.class.in_locale(user) { password_notice(user, action) }
    end

    def email_changed(user_id, previous_email)
      user = find_user(user_id)
      return unless self.class.email_changed_sendable?(user, previous_email)

      self.class.in_locale(user) { changed_notice(user, previous_email) }
    end

    def invite(user_id)
      user = find_user(user_id)
      return unless InviteMail.sendable?(user)

      self.class.in_locale(user) { InviteMail.fill(self, user) }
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
      mail(to: code_recipient(challenge), subject: copy.fetch(:title))
    end

    def changed_notice(user, previous_email)
      copy = self.class.email_changed_copy(user.email)
      assign_copy(copy)
      mail(to: previous_email, subject: copy.fetch(:heading))
    end

    def password_notice(user, action)
      copy = self.class.password_changed_copy(action)
      assign_copy(copy)
      mail(to: user.email, subject: copy.fetch(:heading))
    end

    def code_recipient(challenge)
      return challenge.target_email if challenge.email_change?

      challenge.user.email
    end

    def sign_in_mail(user, raw_token)
      copy = self.class.sign_in_copy(sign_in_url(raw_token))
      assign_copy(copy)
      @button = I18n.t("recording_studio_user.auth.sign_in_link.button")
      mail(to: user.email, subject: copy.fetch(:heading))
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
