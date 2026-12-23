# frozen_string_literal: true

require "test_helper"

class HeadlessVerifyOtpBindingTest < ActiveSupport::TestCase
  setup do
    Rails.cache.clear
    ActionMailer::Base.deliveries.clear
  end

  test "presented binding verifies without a session and session binding stays required" do
    user = RecordingStudioUser.create_unconfirmed_user!(email: "presented-#{SecureRandom.hex(4)}@example.com")
    challenge = RecordingStudioUser::OtpChallenge.issue_for!(user: user, purpose: "registration", code: "123456")

    mismatch = RecordingStudioUser.verify_otp!(
      challenge_id: challenge.id,
      code: "123456",
      purpose: "registration",
      session: {}
    )
    refute mismatch.success?
    assert_equal :session_mismatch, mismatch.reason
    refute challenge.reload.consumed?

    presented = RecordingStudioUser.verify_otp!(
      challenge_id: challenge.id,
      code: "123456",
      purpose: "registration",
      session: nil,
      binding: :presented
    )
    assert presented.success?
    assert challenge.reload.consumed?
  end
end
