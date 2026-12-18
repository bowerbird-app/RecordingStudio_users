# frozen_string_literal: true

module RecordingStudioUser
  # An email from a query string is only filled into the sign-in field when it
  # is a single plain address. Anything else is ignored. Nothing is submitted.
  module AuthEmailPrefill
    EMAIL = /\A[^@\s]+@[^@\s]+\z/
    MAX_LENGTH = 254

    module_function

    def safe_email(value)
      email = value.to_s.strip
      return if email.blank? || email.length > MAX_LENGTH
      return if email.match?(/[[:cntrl:]]/)
      return unless email.match?(EMAIL)

      email
    end
  end
end
