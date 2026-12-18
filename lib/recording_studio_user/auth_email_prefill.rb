# frozen_string_literal: true

module RecordingStudioUser
  # An email from a query string is only filled into the sign-in field when it
  # is a single plain address. Anything else is ignored. Nothing is submitted.
  module AuthEmailPrefill
    EMAIL = /\A[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}\z/
    MAX_LENGTH = 254

    module_function

    def safe_email(value)
      raw = value.to_s
      return if raw.match?(/[[:cntrl:]]/)

      email = raw.strip
      return if email.blank? || email.length > MAX_LENGTH
      return unless email.match?(EMAIL)

      email
    end
  end
end
