# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class RememberSignInTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  REMEMBER_COOKIE = "remember_user_token"
  NEW_PASSWORD = "NewPassword123!"

  setup do
    @remember = RecordingStudioUser.config.remember_me_on_sign_in
    RecordingStudioUser.config.remember_me_on_sign_in = true
    Rails.cache.clear
  end

  teardown do
    RecordingStudioUser.config.remember_me_on_sign_in = @remember
    OmniAuth.config.mock_auth[:google_oauth2] = nil
    restore_user_respond_to!
  end

  test "password sign-in sets a remember cookie" do
    user = password_user("password")

    post user_session_path, params: { user: { email: user.email, password: "Password123!", remember_me: "0" } }

    assert_remembered user
  end

  test "otp sign-in remembers a passwordless account" do
    user = passwordless_user("otp")

    post "#{new_user_session_path}/otp", params: { user: { email: user.email } }
    assert_redirected_to verify_user_session_path
    post verify_user_session_path, params: { code: login_code(user) }

    assert_remembered user
  end

  test "sign-in link remembers a passwordless account" do
    user = passwordless_user("link")
    raw, _link = RecordingStudioUser::SignInLink.issue!(user)

    post recording_studio_users.sign_in_link_path, params: { sign_in_token: raw }

    assert_remembered user
  end

  test "oauth sign-in remembers a passwordless account" do
    email = "oauth-remember-#{SecureRandom.hex(4)}@example.com"
    mock_google!(uid: "remember-#{SecureRandom.hex(4)}", email: email)

    get user_google_oauth2_omniauth_callback_path

    user = User.find_by!(email: email)
    assert user.encrypted_password.blank?
    assert_remembered user
  end

  test "remember_me_on_sign_in false skips the cookie" do
    RecordingStudioUser.config.remember_me_on_sign_in = false
    user = password_user("opt-out")

    post user_session_path, params: { user: { email: user.email, password: "Password123!", remember_me: "1" } }

    assert_redirected_to root_path
    assert_nil user.reload.remember_token
    assert_nil cookies[REMEMBER_COOKIE]
  end

  test "passwordless sign-in skips remember when the remember_token column is absent" do
    user = passwordless_user("no-column")
    hide_remember_token_column!

    post "#{new_user_session_path}/otp", params: { user: { email: user.email } }
    assert_redirected_to verify_user_session_path
    post verify_user_session_path, params: { code: login_code(user) }

    assert_response :redirect
    assert_nil cookies[REMEMBER_COOKIE]
    assert_nil user.reload.remember_created_at
  end

  test "sign-out revokes the remember token" do
    user = password_user("sign-out")
    post user_session_path, params: { user: { email: user.email, password: "Password123!" } }
    old_cookie = cookies[REMEMBER_COOKIE]
    assert user.reload.remember_token.present?

    delete destroy_user_session_path

    assert_nil user.reload.remember_token
    assert_nil user.remember_created_at
    assert_predicate cookies[REMEMBER_COOKIE], :blank?
    refute_remembered_session old_cookie
  end

  test "password change invalidates the old remember token and refreshes this browser" do
    user = password_user("change")
    post user_session_path, params: { user: { email: user.email, password: "Password123!" } }
    old_token = user.reload.remember_token
    old_cookie = cookies[REMEMBER_COOKIE]

    post recording_studio_users.password_profile_path
    post recording_studio_users.verify_password_profile_path, params: { code: password_change_code(user) }
    post recording_studio_users.new_password_profile_path, params: { password: NEW_PASSWORD }

    assert_redirected_to recording_studio_users.profile_path
    follow_redirect!
    assert_response :success
    user.reload
    refute_equal old_token, user.remember_token
    assert user.remember_token.present?
    refute_equal old_cookie, cookies[REMEMBER_COOKIE]
    assert_remembered_session cookies[REMEMBER_COOKIE], user
    refute_remembered_session old_cookie
  end

  test "password reset without automatic sign-in clears the token and skips the cookie" do
    user = password_user("reset-no-sign-in")
    user.update_columns(remember_token: "planted-reset", remember_created_at: 1.day.ago)
    previous = User.sign_in_after_reset_password
    User.sign_in_after_reset_password = false

    reset_password(user)

    assert_nil user.reload.remember_token
    assert_nil user.remember_created_at
    assert_predicate cookies[REMEMBER_COOKIE], :blank?
  ensure
    User.sign_in_after_reset_password = previous
  end

  test "password reset of an unconfirmed account clears the token and skips the cookie" do
    user = RecordingStudioUser.create_user!(
      email: "remember-unconfirmed-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Remember",
      last_name: "User",
      time_zone: "UTC",
      confirm: false
    )
    refute_predicate user, :active_for_authentication?
    user.update_columns(remember_token: "planted-unconfirmed", remember_created_at: 1.day.ago)

    reset_password(user)

    assert_nil user.reload.remember_token
    assert_nil user.remember_created_at
    assert_predicate cookies[REMEMBER_COOKIE], :blank?
  end

  test "email change invalidates the old remember token and refreshes this browser" do
    user = password_user("email")
    post user_session_path, params: { user: { email: user.email, password: "Password123!" } }
    old_token = user.reload.remember_token
    old_cookie = cookies[REMEMBER_COOKIE]
    target = "next-#{SecureRandom.hex(4)}@example.com"

    post recording_studio_users.email_profile_path, params: { email: target, current_password: "Password123!" }
    assert_redirected_to recording_studio_users.verify_email_profile_path
    code = email_change_code(user)
    post recording_studio_users.verify_email_profile_path, params: { code: code }

    assert_redirected_to recording_studio_users.profile_path
    follow_redirect!
    assert_response :success
    user.reload
    assert_equal target, user.email
    refute_equal old_token, user.remember_token
    assert user.remember_token.present?
    refute_equal old_cookie, cookies[REMEMBER_COOKIE]
    assert_remembered_session cookies[REMEMBER_COOKIE], user
    refute_remembered_session old_cookie
  end

  test "password reset invalidates the old remember token and signs this browser in" do
    user = password_user("reset")
    post user_session_path, params: { user: { email: user.email, password: "Password123!" } }
    old_token = user.reload.remember_token
    old_cookie = cookies[REMEMBER_COOKIE]
    raw, encrypted = Devise.token_generator.generate(User, :reset_password_token)
    user.update_columns(reset_password_token: encrypted, reset_password_sent_at: Time.current)

    open_session do |other|
      other.put user_password_path, params: {
        user: {
          reset_password_token: raw,
          password: NEW_PASSWORD,
          password_confirmation: NEW_PASSWORD
        }
      }
      other.assert_redirected_to other.root_path
      @reset_cookie = other.cookies[REMEMBER_COOKIE]
    end

    user.reload
    assert user.valid_password?(NEW_PASSWORD)
    refute_equal old_token, user.remember_token
    assert user.remember_token.present?
    assert_remembered_session @reset_cookie, user
    refute_remembered_session old_cookie
  end

  test "remember_token is filtered from logs" do
    filtered = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)

    assert_equal "[FILTERED]", filtered.filter(remember_token: "secret")[:remember_token]
  end

  private

  def assert_remembered(user)
    user.reload
    assert user.remember_token.present?, "expected a remember token"
    assert user.remember_created_at.present?
    assert cookies[REMEMBER_COOKIE].present?
    assert_remembered_session cookies[REMEMBER_COOKIE], user
  end

  def assert_remembered_session(cookie, user)
    with_only_remember_cookie(cookie) do |other|
      other.get "/"
      assert_equal user.id, other.session["warden.user.user.key"]&.dig(0, 0)
    end
  end

  def refute_remembered_session(cookie)
    with_only_remember_cookie(cookie) do |other|
      other.get "/"
      assert_nil other.session["warden.user.user.key"]
      other.assert_redirected_to "/users/sign_in"
    end
  end

  def with_only_remember_cookie(cookie)
    open_session do |other|
      other.reset!
      other.cookies[REMEMBER_COOKIE] = cookie
      yield other
    end
  end

  def password_user(label)
    user = RecordingStudioUser.create_user!(
      email: "remember-#{label}-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Remember",
      last_name: "User",
      time_zone: "UTC",
      confirm: true
    )
    accept_pending_live_terms!(user)
    user
  end

  def passwordless_user(label)
    user = password_user(label)
    user.update_columns(encrypted_password: "", registered_with: "otp")
    user
  end

  def login_code(user)
    RecordingStudioUser::OtpChallenge.where(user: user, purpose: "login", consumed_at: nil, revoked_at: nil)
                                     .order(created_at: :desc)
                                     .first!
                                     .decrypt_delivery_code!
  end

  def reset_password(user)
    raw, encrypted = Devise.token_generator.generate(User, :reset_password_token)
    user.update_columns(reset_password_token: encrypted, reset_password_sent_at: Time.current)
    put user_password_path, params: {
      user: {
        reset_password_token: raw,
        password: NEW_PASSWORD,
        password_confirmation: NEW_PASSWORD
      }
    }
  end

  def email_change_code(user)
    RecordingStudioUser::OtpChallenge.where(user: user, purpose: "email_change", consumed_at: nil, revoked_at: nil)
                                     .order(created_at: :desc)
                                     .first!
                                     .decrypt_delivery_code!
  end

  def password_change_code(user)
    RecordingStudioUser::OtpChallenge.where(user: user, purpose: "password_change", consumed_at: nil, revoked_at: nil)
                                     .order(created_at: :desc)
                                     .first!
                                     .decrypt_delivery_code!
  end

  def mock_google!(uid:, email:)
    OmniAuth.config.test_mode = true
    OmniAuth.config.mock_auth[:google_oauth2] = OmniAuth::AuthHash.new(
      provider: "google_oauth2",
      uid: uid,
      info: { email: email, name: "Remember OAuth", first_name: "Remember", last_name: "OAuth" }
    )
  end

  def hide_remember_token_column!
    return if User.method_defined?(:respond_to_with_remember_token?)

    User.class_eval do
      alias_method :respond_to_with_remember_token?, :respond_to?

      def respond_to?(name, include_all = false)
        return false if name.to_sym == :remember_token

        respond_to_with_remember_token?(name, include_all)
      end
    end
  end

  def restore_user_respond_to!
    return unless User.method_defined?(:respond_to_with_remember_token?)

    User.class_eval do
      alias_method :respond_to?, :respond_to_with_remember_token?
      remove_method :respond_to_with_remember_token?
    end
  end
end
