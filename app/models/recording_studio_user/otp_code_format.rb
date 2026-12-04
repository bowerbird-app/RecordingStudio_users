# frozen_string_literal: true

module RecordingStudioUser
  # Display grouping for a six-digit code. Verification still accepts the digits alone.
  module OtpCodeFormat
    def display_code(code)
      digits = code.to_s
      return digits unless digits.match?(/\A\d{6}\z/)

      "#{digits[0, 3]}-#{digits[3, 3]}"
    end

    def normalize_submitted_code(submitted)
      submitted.to_s.gsub(/[[:space:]-]/, "")
    end
  end
end
