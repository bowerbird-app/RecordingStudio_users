# frozen_string_literal: true

require "test_helper"

class EmailChangeOtpTest < ActiveSupport::TestCase
  setup do
    @previous_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    ActionMailer::Base.deliveries.clear
    @user = confirmed_user("email-change")
  end

  teardown do
    Rails.cache = @previous_cache
  end

  test "the limit follows the new address and a later address replaces the open code" do
    current_digest = email_digest(@user.email)
    RecordingStudioUser::Services::OtpRateLimiter.allow_request!(scope: :issue, key: current_digest, type: :email)
    first_address = unique_email("first")

    first = issue(first_address)
    repeat = issue(first_address)

    assert first.issued?
    assert repeat.throttled?
    refute first.challenge.reload.revoked?
    assert_equal first_address, first.challenge.target_email
    assert Rails.cache.read("recording_studio_user:otp:rl:account:#{email_digest(first_address)}").present?
    assert_code_secret(first.challenge)

    Rails.cache.clear
    second_address = unique_email("second")
    second = issue(second_address)

    assert second.issued?
    assert first.challenge.reload.revoked?
    assert_equal second_address, second.challenge.target_email
    assert_equal [second_address], ActionMailer::Base.deliveries.last.to
  end

  test "a blank new address, an unconfirmed account, and an otp lock send nothing" do
    blank = issue("   ")
    assert blank.suppressed?
    assert_nil blank.challenge

    unconfirmed = RecordingStudioUser.create_unconfirmed_user!(email: unique_email("unconfirmed"))
    hidden = RecordingStudioUser::Services::IssueOtp.call(
      user: unconfirmed,
      purpose: "email_change",
      target_email: unique_email("hidden")
    )
    assert hidden.suppressed?
    assert_nil hidden.challenge

    RecordingStudioUser::SignInLock.create!(user: @user, kind: "otp", locked_at: Time.current)
    locked = issue(unique_email("locked"))
    assert locked.suppressed?
    assert_nil locked.challenge
    refute RecordingStudioUser::OtpChallenge.exists?(user: @user, purpose: "email_change")
    assert_empty ActionMailer::Base.deliveries
  end

  test "resend without the stored address sends nothing" do
    issued = issue(unique_email("resend"))
    Rails.cache.clear

    resent = RecordingStudioUser.resend_otp!(user: @user, purpose: "email_change", target_email: nil)

    assert resent.suppressed?
    refute issued.challenge.reload.revoked?
    assert_equal 1, ActionMailer::Base.deliveries.size
  end

  test "a failed email write rolls back the consumed code" do
    issued = issue(unique_email("rollback"))
    challenge = issued.challenge
    code = challenge.decrypt_delivery_code!
    raised = false

    assert_raises(RuntimeError) do
      RecordingStudioUser::Services::VerifyOtp.call(
        challenge_id: challenge.id,
        code: code,
        purpose: "email_change",
        session: session_for(challenge),
        after_success: lambda { |_challenge|
          raised = true
          raise "rollback"
        }
      )
    end

    assert raised
    refute challenge.reload.consumed?
    assert_equal @user.email, @user.reload.email
  end

  test "a session for a different challenge does not burn an attempt" do
    issued = issue(unique_email("session"))
    challenge = issued.challenge

    result = RecordingStudioUser::Services::VerifyOtp.call(
      challenge_id: challenge.id,
      code: challenge.decrypt_delivery_code!,
      purpose: "email_change",
      session: { otp_challenge_id: SecureRandom.uuid, otp_purpose: "email_change" }
    )

    assert_equal :session_mismatch, result.reason
    refute result.success?
    assert_equal 0, challenge.reload.attempts_count
    refute challenge.consumed?
  end

  private

  def issue(target_email)
    RecordingStudioUser::Services::IssueOtp.call(
      user: @user,
      purpose: "email_change",
      target_email: target_email,
      request: nil,
      session: nil
    )
  end

  def session_for(challenge)
    { otp_challenge_id: challenge.id, otp_purpose: "email_change", otp_user_id: @user.id }
  end

  def email_digest(email)
    RecordingStudioUser::Services::OtpRateLimiter.email_key(email)
  end

  def unique_email(label)
    "#{label}-#{SecureRandom.hex(4)}@example.com"
  end

  def confirmed_user(label)
    RecordingStudioUser.create_user!(
      email: unique_email(label),
      password: "Password123!",
      first_name: "Code",
      last_name: "User",
      time_zone: "UTC",
      confirm: true
    )
  end

  def assert_code_secret(challenge)
    code = challenge.decrypt_delivery_code!
    visible = challenge.attributes.except("delivery_code_ciphertext")

    refute_includes visible.to_json, code
    refute_equal code, challenge.code_digest
    refute_equal code, challenge.delivery_code_ciphertext
  end
end
