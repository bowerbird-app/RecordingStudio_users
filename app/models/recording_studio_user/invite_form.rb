# frozen_string_literal: true

module RecordingStudioUser
  class InviteForm
    include ActiveModel::Model

    attr_accessor :first_name, :last_name
    attr_reader :email

    validates :email, presence: true
    validate :email_is_safe

    def self.from(raw)
      attributes = raw.respond_to?(:permit) ? raw.permit(:email, :first_name, :last_name).to_h : {}
      new(attributes)
    end

    def email=(value)
      @email = value.to_s.strip
    end

    private

    def email_is_safe
      return if email.blank?
      return if AuthEmailPrefill.safe_email(email)

      errors.add(:email, I18n.t("recording_studio_user.admin.invites.email_invalid"))
    end
  end
end
