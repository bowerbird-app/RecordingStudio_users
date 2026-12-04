# frozen_string_literal: true

module RecordingStudioUser
  # One-time sign-in link issued while codes are paused. Only the digest is stored.
  class SignInLink < ApplicationRecord
    self.table_name = "recording_studio_user_sign_in_links"

    HMAC_SALT = "recording studio sign in link"

    belongs_to :user, class_name: RecordingStudioUser.config.user_class_name

    validates :token_digest, :expires_at, presence: true

    def self.deliver!(user)
      return false if user.blank?

      raw, link = issue!(user)
      OtpDeliveryDeferral.schedule do
        AuthMailer.deliver(AuthMailer.sign_in_link(user.id, raw, link.id))
      end
      true
    rescue StandardError => e
      Rails.logger.error("RecordingStudioUser sign-in link email failed: #{e.class}")
      false
    end

    def self.authenticate!(token)
      return if token.blank?

      link = find_by(token_digest: digest(token))
      return if link.nil?

      link.with_lock { consume!(link) }
    end

    # Read-only. Opening the link must not consume it or change the row.
    def self.pending_user(token)
      return if token.blank?

      link = find_by(token_digest: digest(token))
      return if link.nil? || spent?(link)

      user = link.user
      user if user&.confirmed? && user.active_for_authentication?
    end

    def self.issue!(user)
      raw = SecureRandom.urlsafe_base64(32)
      link = transaction do
        retire_unused!(user)
        create!(user: user, token_digest: digest(raw), expires_at: link_expires_at)
      end
      [raw, link]
    end

    def self.digest(token)
      OpenSSL::HMAC.hexdigest("SHA256", hmac_key, token.to_s)
    end

    def self.consume!(link)
      return if spent?(link)

      user = link.user
      link.update!(consumed_at: Time.current)
      user if user&.confirmed? && user.active_for_authentication?
    end
    private_class_method :consume!

    def self.spent?(link)
      link.consumed_at.present? || link.expires_at <= Time.current
    end
    private_class_method :spent?

    def self.retire_unused!(user)
      return if user.blank? || user.id.blank?

      where(user_id: user.id, consumed_at: nil).update_all(consumed_at: Time.current, updated_at: Time.current)
    end

    def self.link_expires_at
      RecordingStudioUser.config.otp_expires_in.from_now
    end
    private_class_method :link_expires_at

    def self.hmac_key
      ActiveSupport::KeyGenerator.new(Rails.application.secret_key_base).generate_key(HMAC_SALT, 32)
    end
    private_class_method :hmac_key
  end
end
