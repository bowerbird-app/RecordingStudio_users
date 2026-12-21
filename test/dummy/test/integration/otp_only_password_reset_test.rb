# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class OtpOnlyPasswordResetTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    ActionMailer::Base.deliveries.clear
    Rails.cache.clear
  end

  test "an active OTP-only user signs in with the emailed code and lands on the password page" do
    user = confirm_otp_user!("otp-reset-flow")
    accept_pending_live_terms!(user)
    sign_out :user
    ActionMailer::Base.deliveries.clear

    post user_password_path, params: { user: { email: user.email } }

    assert_redirected_to verify_user_session_path
    assert_equal I18n.t("recording_studio_user.auth.sign_in_with_sent_code"), flash[:notice]
    assert_equal user.email, session[:auth_email]
    assert_equal recording_studio_users.edit_password_profile_path, session["user_return_to"]
    assert session[:otp_challenge_id].present?
    assert_equal 1, login_code_mails(user).size
    refute reset_mail?(user)

    follow_redirect!
    assert_response :success
    assert_includes response.body, I18n.t("recording_studio_user.auth.sign_in_with_sent_code")
    assert_select "input[name='code']"

    post verify_user_session_path, params: { code: login_code(user) }

    assert_redirected_to recording_studio_users.edit_password_profile_path
    follow_redirect!
    assert_response :success
    assert_includes response.body, I18n.t("recording_studio_user.profile.password_change.set_title")
  end

  test "a password-enabled user still gets reset instructions and the neutral response" do
    user = password_user("otp-reset-password")
    ActionMailer::Base.deliveries.clear

    post user_password_path, params: { user: { email: user.email } }

    assert_neutral_reset
    assert_equal 1, ActionMailer::Base.deliveries.size
    assert reset_mail?(user)
    refute login_code_challenge?(user)
  end

  test "an OTP-registered user who already set a password still gets reset instructions" do
    user = confirm_otp_user!("otp-reset-has-password")
    user.update!(password: "Password123!", password_confirmation: "Password123!")
    sign_out :user
    ActionMailer::Base.deliveries.clear

    post user_password_path, params: { user: { email: user.email } }

    assert_neutral_reset
    assert reset_mail?(user)
    refute login_code_challenge?(user)
  end

  test "an unknown email keeps the neutral reset response and sends nothing" do
    unknown = "otp-reset-unknown-#{SecureRandom.hex(4)}@example.com"

    post user_password_path, params: { user: { email: unknown } }

    assert_neutral_reset
    assert_empty ActionMailer::Base.deliveries
    assert_nil session[:otp_challenge_id]
  end

  test "an unconfirmed OTP user keeps the neutral reset response and sends no code" do
    email = "otp-reset-pending-#{SecureRandom.hex(4)}@example.com"
    post "#{new_user_registration_path}/otp", params: { user: { email: email } }
    user = User.find_by!(email: email)
    ActionMailer::Base.deliveries.clear

    post user_password_path, params: { user: { email: email } }

    assert_neutral_reset
    assert_empty ActionMailer::Base.deliveries
    refute login_code_challenge?(user)
  end

  test "an inactive OTP-only user keeps the neutral reset response and sends no code" do
    user = confirm_otp_user!("otp-reset-inactive")
    sign_out :user
    ActionMailer::Base.deliveries.clear

    with_disabled_email(user.email) do
      post user_password_path, params: { user: { email: user.email } }
    end

    assert_neutral_reset
    assert_empty ActionMailer::Base.deliveries
    refute login_code_challenge?(user)
  end

  test "a spent password-reset limit keeps the neutral response and sends no OTP" do
    previous_cache = Rails.cache
    config = RecordingStudioUser.config
    original_limit = config.password_reset_email_limit
    user = confirm_otp_user!("otp-reset-throttled")
    sign_out :user
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    config.password_reset_email_limit = 1

    post user_password_path,
         params: { user: { email: user.email } },
         env: { "REMOTE_ADDR" => "203.0.113.80" }
    assert_redirected_to verify_user_session_path

    ActionMailer::Base.deliveries.clear
    post user_password_path,
         params: { user: { email: user.email } },
         env: { "REMOTE_ADDR" => "203.0.113.80" }

    assert_neutral_reset
    assert_empty ActionMailer::Base.deliveries
  ensure
    config.password_reset_email_limit = original_limit
    Rails.cache = previous_cache
  end

  private

  def confirm_otp_user!(label)
    email = "#{label}-#{SecureRandom.hex(4)}@example.com"
    post "#{new_user_registration_path}/otp", params: { user: { email: email } }
    user = User.find_by!(email: email)
    challenge = RecordingStudioUser::OtpChallenge.where(
      user: user, purpose: "registration", consumed_at: nil, revoked_at: nil
    ).order(created_at: :desc).first!
    post "#{verify_user_registration_path}", params: { code: challenge.decrypt_delivery_code! }
    user.reload
  end

  def password_user(label)
    user = RecordingStudioUser.create_user!(
      email: "#{label}-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Reset",
      last_name: "Password",
      time_zone: "UTC",
      confirm: true
    )
    accept_pending_live_terms!(user)
    sign_out :user
    user
  end

  def login_code(user)
    RecordingStudioUser::OtpChallenge.where(user: user, purpose: "login", consumed_at: nil, revoked_at: nil)
                                     .order(created_at: :desc)
                                     .first!
                                     .decrypt_delivery_code!
  end

  def login_code_challenge?(user)
    RecordingStudioUser::OtpChallenge.exists?(user: user, purpose: "login", consumed_at: nil, revoked_at: nil)
  end

  def login_code_mails(user)
    ActionMailer::Base.deliveries.select { |mail| mail.to == [user.email] }
  end

  def reset_mail?(user)
    ActionMailer::Base.deliveries.any? do |mail|
      mail.to == [user.email] && mail.body.encoded.include?("reset_password_token")
    end
  end

  def assert_neutral_reset
    assert_redirected_to new_user_session_path
    assert_equal I18n.t("devise.passwords.send_instructions"), flash[:notice]
    refute_match(/not found/i, flash[:notice].to_s)
  end

  def with_disabled_email(email)
    User.class_eval do
      alias_method :active_for_authentication_without_test_disable, :active_for_authentication?
      define_method(:active_for_authentication?) do
        return false if self.email == email

        active_for_authentication_without_test_disable
      end
    end
    yield
  ensure
    User.class_eval do
      alias_method :active_for_authentication?, :active_for_authentication_without_test_disable
      remove_method :active_for_authentication_without_test_disable
    end
  end
end
