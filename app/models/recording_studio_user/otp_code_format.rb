# frozen_string_literal: true

module RecordingStudioUser
  # Six-digit codes are shown as digits only. Verification still accepts a pasted dash.
  module OtpCodeFormat
    def display_code(code)
      code.to_s
    end

    def normalize_submitted_code(submitted)
      submitted.to_s.gsub(/[[:space:]-]/, "")
    end
  end
end
