# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class PasswordSignInFallbackTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  PASSWORD = "Password123!"

  setup do
    ActionMailer::Base.deliveries.clear
    Rails.cache.clear
    @config = RecordingStudioUser.config
    @originals = {
      primary_login_type: @config.primary_login_type,
      password_change_enabled: @config.password_change_enabled
    }
    @config.primary_login_type = :otp
    @config.password_change_enabled = true
  end

  teardown do
    @config.password_change_enabled = @originals.fetch(:password_change_enabled)
    @config.primary_login_type = @originals.fetch(:primary_login_type)
  end

  test "otp sign-in verify offers password fallback and password sign-in succeeds" do
    user = password_user("fallback")

    post new_user_session_path, params: { user: { email: user.email } }
    assert_redirected_to verify_user_session_path
    follow_redirect!

    assert_response :success
    assert_select "a[href='#{new_user_session_path}/password']",
                  text: I18n.t("recording_studio_user.sessions.use_password_instead")
    assert_equal user.email, session[:auth_email]

    get "#{new_user_session_path}/password"
    assert_response :success
    assert_equal user.email, session[:auth_email]
    assert_select "input[type='hidden'][name='user[email]'][value='#{user.email}']"
    assert_includes response.body, user.email
    assert_select "input[type='password'][name='user[password]']"
    assert_select "a[href='#{new_user_password_path}']",
                  text: I18n.t("recording_studio_user.auth.forgot_password")
    assert_select "button", text: I18n.t("recording_studio_user.sessions.email_sign_in_code")

    get verify_user_session_path
    assert_response :success
    assert_select "a[href='#{new_user_session_path}/password']",
                  text: I18n.t("recording_studio_user.sessions.use_password_instead")
    assert_equal user.email, session[:auth_email]

    get "#{new_user_session_path}/password"
    post user_session_code_path, params: { user: { email: user.email } }
    assert_redirected_to verify_user_session_path
    follow_redirect!
    assert_response :success
    assert_select "input[name='code']"
    assert_equal user.email, session[:auth_email]

    get "#{new_user_session_path}/password"
    post user_session_path, params: { user: { email: user.email, password: PASSWORD } }
    assert_redirected_to root_path
    assert_equal user.id, session["warden.user.user.key"]&.dig(0, 0)
  end

  test "otp sign-in verify hides the password fallback when password change is off" do
    @config.password_change_enabled = false
    user = password_user("no-fallback")

    post new_user_session_path, params: { user: { email: user.email } }
    assert_redirected_to verify_user_session_path
    follow_redirect!

    assert_response :success
    assert_select "input[name='code']"
    refute_includes response.body, I18n.t("recording_studio_user.sessions.use_password_instead")
    assert_select "a[href='#{new_user_session_path}/password']", count: 0
  end

  test "sign-up otp verify does not offer the password fallback" do
    email = "signup-fallback-#{SecureRandom.hex(4)}@example.com"

    post new_user_registration_path, params: { user: { email: email } }
    assert_redirected_to verify_user_registration_path
    follow_redirect!

    assert_response :success
    assert_select "input[name='code']"
    refute_includes response.body, I18n.t("recording_studio_user.sessions.use_password_instead")
    assert_select "a[href='#{new_user_session_path}/password']", count: 0
  end

  private

  def password_user(label)
    user = RecordingStudioUser.create_user!(
      email: "password-fallback-#{label}-#{SecureRandom.hex(4)}@example.com",
      password: PASSWORD,
      first_name: "Pass",
      last_name: "Word",
      time_zone: "UTC",
      confirm: true
    )
    accept_pending_live_terms!(user)
    sign_out :user
    user
  end
end
