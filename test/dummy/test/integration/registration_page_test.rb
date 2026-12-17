# frozen_string_literal: true

require "test_helper"

class RegistrationPageTest < ActionDispatch::IntegrationTest
  AUTH_REGISTRATIONS_VIEW = RecordingStudioUser::Engine.root.join(
    "app/views/recording_studio_user/auth/registrations/new.html.erb"
  ).freeze
  AUTH_PASSWORD_VIEW = RecordingStudioUser::Engine.root.join(
    "app/views/recording_studio_user/auth/registrations/password.html.erb"
  ).freeze
  AUTH_SIGNUP_NOTICES = RecordingStudioUser::Engine.root.join(
    "app/views/recording_studio_user/auth/_signup_notices.html.erb"
  ).freeze

  test "sign up paints Flatpack email only without confirmation by default" do
    original = RecordingStudioUser.config.primary_login_type
    RecordingStudioUser.config.primary_login_type = :email

    get new_user_registration_path

    assert_response :success
    assert_select "html[data-theme='rounded']"
    assert_select "input[type='email']", count: 0
    assert_select "label", text: "Email", count: 0
    assert_select "input#user_password[type='password']", count: 0
    assert_select "input#user_password_confirmation", count: 0
    assert_select "a[href='#{new_user_registration_path}/email']", text: "Continue with email"
    assert_select "body", text: /Avery|admin@admin.com/, count: 0
    refute_includes response.body, "Continue with email OTP"
    refute_includes response.body, "Continue with password"
    refute_includes response.body, "/sign_up/otp"
    refute_includes response.body, "fixed inset-0"
    source = File.read(AUTH_REGISTRATIONS_VIEW)
    chrome = File.read(
      RecordingStudioUser::Engine.root.join("app/views/recording_studio_user/auth/_chrome.html.erb")
    )
    refute_includes source, "FlatPack::Card::Component"
    refute_includes source, "otp_registration_otp_path"
    assert_includes source, 'layout: "recording_studio_user/auth/shell"'
    refute_includes source, "FlatPack::PageTitle::Component"
    refute_includes chrome, "flat_pack_page_nav"
    assert_select %(body[data-recording-studio-default-layout="true"])
    assert_top_weighted_auth_shell(response.body)
    assert_includes response.body, "max-w-sm"
    assert_includes response.body, "text-center"
    assert_includes response.body, "Already have one?"
    assert_includes response.body, 'href="/users/sign_in"'
    refute_includes response.body, 'href="/recording_studio_users/auth/sign_in"'
    refute_includes response.body, ">Or<"

    %w[Google Microsoft Apple LinkedIn Instagram].each do |label|
      assert_select "form[method='post'] button[type='submit']", text: "Continue with #{label}"
    end

    get "#{new_user_registration_path}/email"
    assert_response :success
    assert_select "input#user_email[type='email'][placeholder='you@company.com']"
    assert_select "button[type='submit']", text: "Continue"
    assert_select "input#user_password[type='password']", count: 0

    email = "no-confirm-#{SecureRandom.hex(4)}@example.com"
    post new_user_registration_path, params: { user: { email: email } }
    assert_redirected_to "#{new_user_registration_path}/password"
    follow_redirect!
    assert_select "input#user_password[type='password']"
    assert_select "button[type='submit']", text: "Sign up"

    assert_difference -> { User.count }, +1 do
      post user_registration_path, params: {
        user: {
          email: email,
          password: "Password123!"
        }
      }
    end
  ensure
    RecordingStudioUser.config.primary_login_type = original
  end

  test "continue with email primary opens password screen" do
    original = RecordingStudioUser.config.primary_login_type
    RecordingStudioUser.config.primary_login_type = :email
    email = "reg-step-#{SecureRandom.hex(4)}@example.com"
    post new_user_registration_path, params: { user: { email: email } }

    assert_redirected_to "#{new_user_registration_path}/password"
    follow_redirect!

    assert_response :success
    assert_select "input[type='hidden'][name='user[email]'][value='#{email}']"
    assert_select "input#user_password[type='password']"
    assert_select "input#user_email[type='email']", count: 0
    assert_select "button[type='submit']", text: "Sign up"
    refute_includes response.body, "Already have one?"
    refute_includes response.body, "Continue with Google"
    password_source = File.read(AUTH_PASSWORD_VIEW)
    refute_includes password_source, "FlatPack::Card::Component"
    assert_includes password_source, 'layout: "recording_studio_user/auth/shell"'
  ensure
    RecordingStudioUser.config.primary_login_type = original
  end

  test "create-password renders configured signup notices and no checkbox" do
    original = RecordingStudioUser.config.primary_login_type
    RecordingStudioUser.config.primary_login_type = :email
    email = "signup-notice-#{SecureRandom.hex(4)}@example.com"

    post new_user_registration_path, params: { user: { email: email } }
    follow_redirect!

    assert_response :success
    assert_select "form" do
      assert_select "input#user_password[type='password']"
      assert_select "button[type='submit']", text: "Sign up"
      assert_select "input[type=checkbox]", count: 0
    end
    assert_includes response.body, "By continuing you agree to the Terms"
    password_source = File.read(AUTH_PASSWORD_VIEW)
    notices = File.read(AUTH_SIGNUP_NOTICES)
    assert_includes password_source, 'render partial: "recording_studio_user/auth/signup_notices"'
    assert_includes notices, "signup_notice_partials"
    refute_match(/checkbox/i, notices)
  ensure
    RecordingStudioUser.config.primary_login_type = original
  end

  test "password sign up path without email sends you back to start" do
    get "#{new_user_registration_path}/password"

    assert_redirected_to "#{new_user_registration_path}/email"
  end

  test "direct OTP sign up page renders email form without primary chooser" do
    get "#{new_user_registration_path}/otp"

    assert_response :success
    assert_select "input[name='user[email]']"
    assert_select "button[type='submit']", text: "Send code"
    assert_select %(body[data-recording-studio-default-layout="true"])
    assert_top_weighted_auth_shell(response.body)
    refute_includes response.body, "Continue with password"
  end

  test "primary otp continue issues a registration code" do
    original = RecordingStudioUser.config.primary_login_type
    RecordingStudioUser.config.primary_login_type = :otp
    email = "primary-otp-reg-#{SecureRandom.hex(4)}@example.com"

    assert_difference -> { User.count }, +1 do
      post new_user_registration_path, params: { user: { email: email } }
    end

    assert_redirected_to verify_user_registration_path
    user = User.find_by!(email: email)
    assert user.registered_with_otp?
    refute user.confirmed?
  ensure
    RecordingStudioUser.config.primary_login_type = original
  end

  test "sign up shows confirmation when the host turns the flag on" do
    original_confirm = RecordingStudioUser.config.require_password_confirmation
    original_primary = RecordingStudioUser.config.primary_login_type
    RecordingStudioUser.config.require_password_confirmation = true
    RecordingStudioUser.config.primary_login_type = :email
    email = "confirm-flag-#{SecureRandom.hex(4)}@example.com"

    post new_user_registration_path, params: { user: { email: email } }
    follow_redirect!

    assert_response :success
    assert_select "html[data-theme='rounded']"
    assert_select "input#user_password[type='password']"
    assert_select "input#user_password_confirmation[type='password']"
    assert_select "button[type='submit']", text: "Sign up"
  ensure
    RecordingStudioUser.config.require_password_confirmation = original_confirm
    RecordingStudioUser.config.primary_login_type = original_primary
  end
end
