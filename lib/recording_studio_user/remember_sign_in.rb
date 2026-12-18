# frozen_string_literal: true

module RecordingStudioUser
  # Sets Devise's remember_me flag so the host cookie is issued.
  # Durations stay on Devise: remember_for, extend_remember_period,
  # expire_all_remember_me_on_sign_out, and rememberable_options.
  module RememberSignIn
    module_function

    def apply!(user)
      return unless eligible?(user)

      user.remember_me = true
    end

    # Passwordless accounts need the remember_token column. A password
    # account can use Devise's password salt until that column exists.
    def eligible?(user)
      return false unless RecordingStudioUser.config.remember_me_on_sign_in?
      return false unless user.respond_to?(:remember_me=)

      user.respond_to?(:remember_token) || password_digest?(user)
    end

    def invalidate!(user)
      return unless user.respond_to?(:remember_token=)

      user.remember_token = nil
      user.remember_created_at = nil if user.respond_to?(:remember_created_at=)
      return unless user.respond_to?(:persisted?) && user.persisted? && user.respond_to?(:update_columns)

      columns = { remember_token: nil }
      columns[:remember_created_at] = nil if user.respond_to?(:remember_created_at=)
      user.update_columns(columns)
    end

    def password_digest?(user)
      user.respond_to?(:encrypted_password) && user.encrypted_password.present?
    end
    private_class_method :password_digest?
  end
end
