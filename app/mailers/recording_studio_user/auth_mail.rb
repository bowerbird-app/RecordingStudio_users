# frozen_string_literal: true

module RecordingStudioUser
  module AuthMail
    def message_for(challenge_id)
      challenge = sendable_challenge(challenge_id)
      return unless challenge

      in_locale(challenge.user) { code_message(challenge) }
    end

    def deliver(delivery)
      silence_logger(Rails.logger) do
        silence_logger(ActionMailer::Base.logger) { delivery.deliver_now }
      end
    end

    def from_address
      RecordingStudioUser.config.mail_from.presence || host_from || ActionMailer::Base.default[:from]
    end

    def sendable_challenge(challenge_id, purposes = nil)
      challenge = OtpChallenge.find_by(id: challenge_id)
      return unless challenge&.deliverable?
      return if purposes && !purposes.include?(challenge.purpose)
      return unless allowed_recipient?(challenge)

      challenge
    end

    def in_locale(user, &)
      I18n.with_locale(locale_for(user), &)
    end

    def code_message(challenge)
      copy = code_copy(challenge)
      return unless copy

      copy.slice(:title, :body, :url)
    end

    def app_name
      Rails.application.class.module_parent_name.to_s
    end

    module EmailChange
      def email_changed_sendable?(user, previous_email)
        return false if user.blank?

        previous = Services::OtpRateLimiter.normalize_email(previous_email)
        current = Services::OtpRateLimiter.normalize_email(user.email)
        previous.present? && previous != current
      end

      def email_changed_copy(email)
        AuthMailCopy.email_changed(email)
      end

      def email_change_recipient?(user, challenge)
        challenge.target_email.present? && user.confirmed? && user.active_for_authentication?
      end

      def code_line_keys(challenge)
        return password_change_line_keys if challenge.password_change?
        return %w[otp.email_change_heading otp.email_change_intro otp.expires_in_minutes] if challenge.email_change?
        return %w[otp.confirm_heading otp.registration_intro otp.expires_in_minutes] if proof?(challenge)

        %w[otp.sign_in_heading otp.login_intro otp.expires_in_minutes]
      end

      def password_change_line_keys
        %w[otp.password_change_heading otp.password_change_intro otp.expires_in_minutes]
      end

      def password_changed_sendable?(user)
        user.present? && user.email.present?
      end

      def password_changed_copy(action)
        AuthMailCopy.password_changed(action)
      end

      def password_change_recipient?(user)
        user.email.present? && user.confirmed? && user.active_for_authentication?
      end
    end
    include EmailChange

    def code_copy(challenge)
      code = challenge.decrypt_delivery_code!
      return if code.blank?

      shown = OtpChallenge.display_code(code)
      lines = code_lines(challenge)
      lines.merge(
        code: shown,
        title: lines.fetch(:heading),
        url: code_url(challenge),
        body: AuthMailCopy.text(lines, shown)
      )
    end

    def sign_in_copy(url)
      lines = sign_in_lines
      lines.merge(url: url, body: AuthMailCopy.text(lines, url))
    end

    def expiry_minutes
      (RecordingStudioUser.config.otp_expires_in / 60).to_i
    end

    private

    def silence_logger(logger, &block)
      logger.respond_to?(:silence) ? logger.silence(&block) : block.call
    end

    def host_from
      return unless defined?(::ApplicationMailer)
      return unless ::ApplicationMailer.respond_to?(:default)

      value = ::ApplicationMailer.default[:from]
      called = value.respond_to?(:call) ? value.call : value
      called.presence
    end

    def allowed_recipient?(challenge)
      user = challenge.user
      return false if user.blank?

      recipient_allowed?(user, challenge)
    end

    def recipient_allowed?(user, challenge)
      case challenge.purpose
      when "confirmation" then PasswordConfirmation.pending?(user)
      when "registration" then !user.confirmed?
      when "login" then user.confirmed? && user.active_for_authentication?
      when "email_change" then email_change_recipient?(user, challenge)
      when "password_change" then password_change_recipient?(user)
      else false
      end
    end

    def locale_for(user)
      code = RecordingStudioUser.profile_for(user)&.locale.to_s
      return I18n.default_locale if code.blank?
      return I18n.default_locale unless I18n.available_locales.map(&:to_s).include?(code)

      code.to_sym
    end

    def code_lines(challenge)
      keys = code_line_keys(challenge)
      copy_lines(keys[0], keys[1], keys[2])
    end

    def sign_in_lines
      copy_lines("otp.sign_in_heading", "auth.sign_in_link.intro", "auth.sign_in_link.expires_in_minutes")
    end

    def copy_lines(heading_key, intro_key, expiry_key)
      AuthMailCopy.lines(heading_key, intro_key, expiry_key, app_name: app_name, minutes: expiry_minutes)
    end

    def code_url(challenge)
      return unless challenge.login?

      "#{RecordingStudioUser.config.mount_path}/otp_codes/#{challenge.id}"
    end

    def proof?(challenge)
      challenge.registration? || challenge.confirmation?
    end
  end
end
