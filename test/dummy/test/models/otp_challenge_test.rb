# frozen_string_literal: true

require "test_helper"

class OtpChallengeTest < ActiveSupport::TestCase
  setup do
    @user = User.new(
      email: "otp-test-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      password_confirmation: "Password123!",
      registered_with: "otp"
    )
    @user.skip_confirmation_notification! if @user.respond_to?(:skip_confirmation_notification!)
    @user.save!(validate: false)
  end

  test "generates six digit codes with leading zeros" do
    codes = 50.times.map { RecordingStudioUser::OtpChallenge.generate_code }
    assert codes.all? { |code| code.match?(/\A\d{6}\z/) }
  end

  test "digest verifies correct code and rejects incorrect code" do
    code = "042815"
    challenge = RecordingStudioUser::OtpChallenge.issue_for!(user: @user, purpose: "registration", code: code)
    assert challenge.verify_code!(code)
    refute challenge.verify_code!("000000")
  end

  test "verify accepts digits alone and a pasted dashed code" do
    code = "713761"
    challenge = RecordingStudioUser::OtpChallenge.issue_for!(user: @user, purpose: "login", code: code)
    assert_equal "713761", RecordingStudioUser::OtpChallenge.display_code(code)
    assert challenge.verify_code!(code)
    assert challenge.verify_code!("713-761")
    assert challenge.verify_code!("713 761")
    refute challenge.verify_code!("713-762")

    result = RecordingStudioUser::Services::VerifyOtp.call(
      challenge_id: challenge.id,
      code: "713-761",
      purpose: "login",
      session: { otp_challenge_id: challenge.id, otp_purpose: "login" }
    )
    assert result.success?
  end

  test "consume clears delivery ciphertext" do
    challenge = RecordingStudioUser::OtpChallenge.issue_for!(user: @user, purpose: "registration", code: "123456")
    assert challenge.delivery_code_ciphertext.present?
    challenge.consume!
    assert_nil challenge.reload.delivery_code_ciphertext
  end

  test "revoke invalidates active challenge" do
    challenge = RecordingStudioUser::OtpChallenge.issue_for!(user: @user, purpose: "registration", code: "123456")
    challenge.revoke!
    refute challenge.active?
    refute challenge.deliverable?
  end

  test "email change requires the new address and other purposes do not" do
    challenge = RecordingStudioUser::OtpChallenge.issue_for!(user: @user, purpose: "login", code: "123456")
    assert_nil challenge.target_email
    refute_includes RecordingStudioUser::OtpChallenge::PROOF_PURPOSES, "email_change"
    refute_includes RecordingStudioUser::OtpChallenge::PROOF_PURPOSES, "password_change"
    password_change = RecordingStudioUser::OtpChallenge.issue_for!(
      user: @user, purpose: "password_change", code: "123456"
    )
    assert_nil password_change.target_email
    assert_predicate password_change, :password_change?

    error = assert_raises(ActiveRecord::RecordInvalid) do
      RecordingStudioUser::OtpChallenge.issue_for!(user: @user, purpose: "email_change", code: "123456")
    end
    assert error.record.errors.of_kind?(:target_email, :blank)
  end

  test "consumed challenge is not deliverable" do
    challenge = RecordingStudioUser::OtpChallenge.issue_for!(user: @user, purpose: "registration", code: "123456")
    challenge.consume!
    refute challenge.deliverable?
  end
end
