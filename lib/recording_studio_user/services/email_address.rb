# frozen_string_literal: true

module RecordingStudioUser
  module Services
    # Strip and downcase an address the same way one-time codes do, then
    # decide whether another account already has it.
    module EmailAddress
      FORMAT = /\A[^@\s]+@[^@\s]+\z/

      module_function

      def normalize(email)
        OtpRateLimiter.normalize_email(email)
      end

      def valid_format?(email)
        normalize(email).match?(FORMAT)
      end

      def taken?(user, email)
        normalized = normalize(email)
        return false if normalized.blank?

        user.class.where.not(id: user.id).where("LOWER(email) = ?", normalized).exists?
      end
    end
  end
end
