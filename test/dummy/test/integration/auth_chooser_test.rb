# frozen_string_literal: true

require "test_helper"

class AuthChooserTest < ActionDispatch::IntegrationTest
  PROVIDERS = %w[Google Microsoft Apple LinkedIn Instagram].freeze

  setup do
    @primary = RecordingStudioUser.config.primary_login_type
    @providers = RecordingStudioUser.config.omniauth_providers
  end

  teardown do
    RecordingStudioUser.config.primary_login_type = @primary
    RecordingStudioUser.config.omniauth_providers = @providers
  end

  test "sign in lists providers then Email and keeps the sign up link" do
    get new_user_session_path

    assert_response :success
    assert_select "h2", text: "Welcome back"
    assert_select "input[type='email']", count: 0
    assert_chooser_order(email_path: "#{new_user_session_path}/email", switch_text: "Don't have an account?")
    assert_select "a[href='/users/sign_up']", text: "Sign up"
    PROVIDERS.each do |label|
      assert_select "form[method='post'] button[type='submit']", text: "Continue with #{label}"
    end
  end

  test "sign up lists providers then Email and keeps the log in link" do
    get new_user_registration_path, params: { variant: "trial" }

    assert_response :success
    assert_select "h2", text: "Start your trial"
    assert_includes response.body, "Fourteen days, on us."
    assert_select "input[type='email']", count: 0
    assert_chooser_order(email_path: "#{new_user_registration_path}/email", switch_text: "Already have one?")
    assert_select "a[href*='/users/sign_in']", text: "Log in"
    assert_select "a[href*='variant=trial'][href*='/sign_up/email']", text: "Continue with email"
    refute_includes css_select("a[href*='/users/sign_in']").first["href"], "variant="
  end

  test "sign in and sign up with no providers render the email page" do
    hide_providers!

    get new_user_session_path

    assert_response :success
    assert_email_page(continue_path: new_user_session_path)
    assert_select "a[href='/users/sign_up']", text: "Sign up"
    assert_select "a[href*='/sign_in/email']", count: 0

    get new_user_registration_path, params: { variant: "trial" }

    assert_response :success
    assert_select "h2", text: "Start your trial"
    assert_email_page(continue_path: new_user_registration_path)
    assert_select "form[action*='variant=trial']"
    assert_select "a[href*='/sign_up/email']", count: 0
  end

  test "sign in Email opens the email page and continues to password or a code" do
    get "#{new_user_session_path}/email"

    assert_response :success
    assert_email_page(continue_path: new_user_session_path)

    post new_user_session_path, params: { user: { email: "member@admin.com" } }
    assert_redirected_to "#{new_user_session_path}/password"
    follow_redirect!
    assert_select "input[type='password']"

    RecordingStudioUser.config.primary_login_type = :otp
    post new_user_session_path, params: { user: { email: "otp@admin.com" } }
    assert_redirected_to verify_user_session_path
  end

  test "sign up Email opens the email page and continues to password or a code" do
    get "#{new_user_registration_path}/email", params: { variant: "trial" }

    assert_response :success
    assert_select "h2", text: "Start your trial"
    assert_email_page(continue_path: new_user_registration_path)
    assert_select "form[action*='variant=trial']"

    email = "chooser-password-#{SecureRandom.hex(4)}@example.com"
    post "#{new_user_registration_path}?variant=trial", params: { user: { email: email } }
    assert_redirected_to "#{new_user_registration_path}/password"

    RecordingStudioUser.config.primary_login_type = :otp
    otp_email = "chooser-otp-#{SecureRandom.hex(4)}@example.com"
    assert_difference -> { User.count }, +1 do
      post new_user_registration_path, params: { user: { email: otp_email } }
    end
    assert_redirected_to verify_user_registration_path
  end

  test "return path and popup survive the email page into password sign in" do
    user = create_password_user!("chooser-return")
    accept_pending_live_terms!(user)

    get new_user_session_path, params: { return_to: "/after-chooser", popup: "1" }
    email_link = css_select("a[href*='/sign_in/email']").first["href"]
    query = Rack::Utils.parse_query(URI.parse(email_link).query)

    assert_equal "/after-chooser", query["return_to"]
    assert_equal "1", query["popup"]

    get email_link

    assert_email_page(continue_path: new_user_session_path)
    assert_equal "/after-chooser", session[RecordingStudioUser::ReturnTo::SESSION_KEY]
    assert_equal true, session[RecordingStudioUser::ReturnTo::POPUP_KEY]
    switch_link = css_select("a[href*='/users/sign_up']").first["href"]
    switch_query = Rack::Utils.parse_query(URI.parse(switch_link).query)
    assert_equal "/after-chooser", switch_query["return_to"]
    assert_equal "1", switch_query["popup"]

    post new_user_session_path, params: { user: { email: user.email } }
    assert_redirected_to "#{new_user_session_path}/password"
    post user_session_path, params: { user: { email: user.email, password: "Password123!" } }

    assert_response :success
    assert_includes response.body, "recording_studio_user:signed_in"
    assert_includes response.body, "/after-chooser"
  end

  test "a sibling that already has an email opens the code page" do
    user = create_password_user!("chooser-handoff")
    accept_pending_live_terms!(user)

    post recording_studio_user_otp_start_path, params: {
      email: user.email,
      return_to: "/after-handoff",
      popup: "1"
    }

    assert_redirected_to recording_studio_user_otp_challenge_path
    refute_includes response.location.to_s, user.email
    follow_redirect!

    assert_response :success
    assert_select "input[name='code']"
    assert_select "input[type='email']", count: 0
    refute_includes response.body, "Continue with Google"
    assert_equal user.email, session[:auth_email]
    assert_select "a[href*='/sign_in/email'][href*='return_to'][href*='popup=1']"
  end

  test "a blank email stays on the email page and a known address matches an unknown one" do
    known = "member@admin.com"
    unknown = "chooser-unknown-#{SecureRandom.hex(4)}@example.com"

    assert_no_difference -> { User.count } do
      post new_user_session_path, params: { user: { email: "  " } }
    end

    assert_response :unprocessable_entity
    assert_email_page(continue_path: new_user_session_path)
    assert_includes response.body, I18n.t("recording_studio_user.auth.enter_email")
    refute_includes response.body, "Continue with Google"

    post new_user_session_path, params: { user: { email: known } }
    known_location = response.location
    post new_user_session_path, params: { user: { email: unknown } }

    assert_equal known_location, response.location
    assert_redirected_to "#{new_user_session_path}/password"
  end

  test "provider buttons post with a CSRF token" do
    original = ActionController::Base.allow_forgery_protection
    ActionController::Base.allow_forgery_protection = true

    [new_user_session_path, new_user_registration_path].each do |path|
      get path

      assert_response :success
      RecordingStudioUser.config.omniauth_provider_names.each do |provider|
        authorize = Rails.application.routes.url_helpers.public_send("user_#{provider}_omniauth_authorize_path")
        assert_select "form[action='#{authorize}'][method='post'] input[name='authenticity_token']", count: 1
      end
    end
  ensure
    ActionController::Base.allow_forgery_protection = original
  end

  private

  def hide_providers!
    RecordingStudioUser.config.omniauth_providers = {
      google_oauth2: { client_id: "", client_secret: "" }
    }
    refute_predicate RecordingStudioUser.config, :omniauth_configured?
  end

  def assert_chooser_order(email_path:, switch_text:)
    body = response.body
    provider_at = body.index("Continue with Google")
    email_at = body.index(email_path)
    switch_at = body.index(ERB::Util.html_escape(switch_text))

    assert provider_at, "provider button missing"
    assert email_at, "email link missing"
    assert switch_at, "switch link missing"
    refute_includes body, ">Or<"
    assert_operator provider_at, :<, email_at
    assert_operator email_at, :<, switch_at
    assert_select "a[href^='#{email_path}']", text: "Continue with email"
    assert_centered_terms
  end

  def assert_email_page(continue_path:)
    assert_select "input[type='email'][name='user[email]'][placeholder='you@company.com']"
    assert_select "input[type='password']", count: 0
    assert_select "button[type='submit']", text: "Continue"
    assert_select "form[action^='#{continue_path}']"
    refute_includes response.body, "Continue with Google"
    assert_centered_terms
  end

  def assert_centered_terms
    assert_select ".text-center", text: /By continuing you agree to the Terms/
  end

  def create_password_user!(label)
    RecordingStudioUser.create_user!(
      email: "#{label}-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Chooser",
      last_name: "User",
      time_zone: "UTC",
      confirm: true
    )
  end
end
