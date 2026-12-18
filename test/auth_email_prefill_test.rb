# frozen_string_literal: true

require "test_helper"

class AuthEmailPrefillTest < Minitest::Test
  def test_accepts_a_plain_address
    assert_equal "ada@example.com", RecordingStudioUser::AuthEmailPrefill.safe_email("  ada@example.com  ")
  end

  def test_rejects_blank_control_and_unsafe_values
    refute RecordingStudioUser::AuthEmailPrefill.safe_email(nil)
    refute RecordingStudioUser::AuthEmailPrefill.safe_email("")
    refute RecordingStudioUser::AuthEmailPrefill.safe_email("ada")
    refute RecordingStudioUser::AuthEmailPrefill.safe_email("ada@example.com\n")
    refute RecordingStudioUser::AuthEmailPrefill.safe_email("a b@example.com")
    refute RecordingStudioUser::AuthEmailPrefill.safe_email("ada@example.com?token=secret")
  end
end
