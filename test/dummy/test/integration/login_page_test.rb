# frozen_string_literal: true

require "test_helper"

class LoginPageTest < ActionDispatch::IntegrationTest
  AUTH_SESSIONS_VIEW = RecordingStudioUser::Engine.root.join(
    "app/views/recording_studio_user/auth/sessions/new.html.erb"
  ).freeze
  AUTH_PASSWORD_VIEW = RecordingStudioUser::Engine.root.join(
    "app/views/recording_studio_user/auth/sessions/password.html.erb"
  ).freeze

  test "login paints Welcome back with email only, no Card or Remember me" do
    get new_user_session_path

    assert_response :success
    assert_select "html[data-theme='rounded']"
    assert_select %(body[data-recording-studio-default-layout="true"])
    assert_select "h1", count: 0
    assert_select "h2", text: "Welcome back"
    assert_select "input[type='email']", count: 0
    assert_select "label", text: "Email", count: 0
    assert_select "input[type='password'][name='user[password]']", count: 0
    assert_select "input[name='user[remember_me]']", count: 0
    assert_select "a[href='#{new_user_session_path}/email']", text: "Continue with email"
    refute_includes response.body, "Remember me"
    refute_includes response.body, "Email OTP"
    refute_includes response.body, "Continue with password"
    refute_includes response.body, "/sign_in/otp"
    refute_includes response.body, "fixed inset-0"
    refute_includes response.body, "place-content-center"
    refute_includes response.body, "Default: admin@admin.com / Password"
    source = File.read(AUTH_SESSIONS_VIEW)
    shell = File.read(
      RecordingStudioUser::Engine.root.join("app/views/recording_studio_user/auth/_shell.html.erb")
    )
    chrome = File.read(
      RecordingStudioUser::Engine.root.join("app/views/recording_studio_user/auth/_chrome.html.erb")
    )
    refute_includes source, "FlatPack::Card::Component"
    refute_includes source, "otp_session_otp_path"
    assert_includes source, 'layout: "recording_studio_user/auth/shell"'
    refute_includes source, "FlatPack::PageTitle::Component"
    assert_includes shell, "flex w-full justify-center pt-[min(18vh,9rem)] pb-12"
    refute_includes shell, "min-h-dvh"
    refute_includes shell, "items-center"
    assert_includes shell, "max-w-sm"
    assert_includes shell, "auth_site_logo"
    refute_includes chrome, "flat_pack_page_nav("
    assert_top_weighted_auth_shell(response.body)
    assert_includes response.body, "max-w-sm"
    assert_includes Nokogiri::HTML(response.body).text, "Don't have an account?"
    assert_includes response.body, "text-center"
    assert_includes response.body, 'href="/users/sign_up"'
    refute_includes response.body, 'href="/recording_studio_users/auth/sign_up"'
    refute_includes response.body, ">Or<"

    %w[Google Microsoft Apple LinkedIn Instagram].each do |label|
      assert_select "form[method='post'] button[type='submit']", text: "Continue with #{label}"
    end
    assert_select "form[method='post'] button[type='submit'] svg", minimum: 5
    refute_includes response.body, "&lt;svg"

    get "#{new_user_session_path}/email"

    assert_response :success
    assert_select "h2", text: "Welcome back"
    assert_select "input[type='email'][name='user[email]'][placeholder='you@company.com']"
    assert_select "button[type='submit']", text: "Continue"
    assert_select "input[type='password']", count: 0
    refute_includes response.body, "Continue with Google"
  end

  test "login shows site square logo when Site Settings has one" do
    skip "recording_studio_site_settings not loaded" unless defined?(RecordingStudioSiteSettings)

    admin_user = User.find_or_initialize_by(email: "admin@admin.com")
    if admin_user.new_record?
      admin_user.password = admin_user.password_confirmation = "Password123!"
      admin_user.skip_confirmation!
      admin_user.save!
    end
    admin_root = AdminRoot.find_or_create_by!(name: "Admin")
    admin_root_recording = RecordingStudio.create_root_recording!(admin_root)
    bootstrap_owner_access!(admin_user, admin_root_recording)

    square = Rails.root.join("db/seeds/square-logo.png")
    assert square.exist?, "dummy seed square logo missing"
    File.open(square, "rb") do |io|
      RecordingStudioSiteSettings.update!(
        admin_root_recording,
        name: "Studio",
        actor: admin_user,
        square_logo_io: io,
        square_logo_filename: "square-logo.png",
        square_logo_content_type: "image/png"
      )
    end

    get new_user_session_path

    assert_response :success
    assert_select "img[alt='Studio'][src*='active_storage']"
    assert_match %r{active_storage[\s\S]*Welcome back}, response.body
    refute_includes response.body, "attachment_preview"
  end

  test "login shows wide site logo when auth_logo is wide" do
    skip "recording_studio_site_settings not loaded" unless defined?(RecordingStudioSiteSettings)

    original = RecordingStudioUser.config.auth_logo
    original_resolver = RecordingStudioUser.config.auth_site_root_resolver
    RecordingStudioUser.config.auth_logo = :wide
    admin_root_recording, actor = prepare_admin_site_root(name: "Auth Logo Wide")
    RecordingStudioUser.config.auth_site_root_resolver = ->(_view) { admin_root_recording }
    attach_site_logo!(admin_root_recording, actor, slot: :wide)

    get new_user_session_path

    assert_response :success
    assert_select "img[alt='Studio'][src*='active_storage'][class*='max-h-16']"
    refute_includes response.body, "object-cover"
    refute_includes response.body, "attachment_preview"
    assert_select "img[alt='Studio'][src*='active_storage']"

    get new_user_registration_path
    assert_response :success
    assert_select "img[alt='Studio'][src*='active_storage'][class*='max-h-16']"
  ensure
    RecordingStudioUser.config.auth_logo = original
    RecordingStudioUser.config.auth_site_root_resolver = original_resolver
  end

  test "login omits the mark when auth_logo is wide and wide is blank" do
    skip "recording_studio_site_settings not loaded" unless defined?(RecordingStudioSiteSettings)

    original = RecordingStudioUser.config.auth_logo
    original_resolver = RecordingStudioUser.config.auth_site_root_resolver
    RecordingStudioUser.config.auth_logo = :wide
    admin_root_recording, actor = prepare_admin_site_root(name: "Auth Logo Omit")
    RecordingStudioUser.config.auth_site_root_resolver = ->(_view) { admin_root_recording }
    attach_site_logo!(admin_root_recording, actor, slot: :square)

    get new_user_session_path

    assert_response :success
    assert RecordingStudioSiteSettings.wide_logo_for(admin_root_recording).blank?
    assert_select "img[src*='active_storage']", count: 0
  ensure
    RecordingStudioUser.config.auth_logo = original
    RecordingStudioUser.config.auth_site_root_resolver = original_resolver
  end

  test "continue with email primary opens password screen" do
    original = RecordingStudioUser.config.primary_login_type
    RecordingStudioUser.config.primary_login_type = :email

    post new_user_session_path, params: { user: { email: "member@admin.com" } }

    assert_redirected_to "#{new_user_session_path}/password"
    follow_redirect!

    assert_response :success
    assert_select "input[type='password'][name='user[password]']"
    assert_select "input[type='hidden'][name='user[email]'][value='member@admin.com']"
    assert_includes response.body, "member@admin.com"
    assert_select "input[type='email']", count: 0
    assert_select "button[type='submit']", text: "Sign in"
    assert_select "a[href='#{new_user_password_path}']", text: "Forgot your password?"
    refute_includes response.body, "Don't have an account?"
    refute_includes response.body, "Continue with Google"
    password_source = File.read(AUTH_PASSWORD_VIEW)
    refute_includes password_source, "FlatPack::Card::Component"
    assert_includes password_source, 'layout: "recording_studio_user/auth/shell"'
  ensure
    RecordingStudioUser.config.primary_login_type = original
  end

  test "password sign in path without email sends you back to start" do
    get "#{new_user_session_path}/password"

    assert_redirected_to "#{new_user_session_path}/email"
  end

  test "password sign in accepts a direct email query and signs in" do
    user = RecordingStudioUser.create_user!(
      email: "direct-password-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Direct",
      last_name: "Password",
      time_zone: "UTC",
      confirm: true
    )
    accept_pending_live_terms!(user)

    get "#{new_user_session_path}/password", params: { email: user.email }

    assert_response :success
    assert_equal user.email, session[:auth_email]
    assert_includes response.body, user.email
    assert_select "input[type='hidden'][name='user[email]'][value='#{user.email}']"
    assert_select "input[type='password'][name='user[password]']"
    assert_select "button", text: I18n.t("recording_studio_user.sessions.email_sign_in_code")

    post user_session_code_path, params: { user: { email: user.email } }
    assert_redirected_to verify_user_session_path
    follow_redirect!
    assert_response :success
    assert_select "input[name='code']"

    get "#{new_user_session_path}/password", params: { email: user.email }
    post user_session_path, params: { user: { email: user.email, password: "Password123!" } }
    assert_redirected_to root_path
    assert_equal user.id, session["warden.user.user.key"]&.dig(0, 0)
  end

  test "password sign in query email replaces a different pending email" do
    get "#{new_user_session_path}/password", params: { email: "first@example.com" }
    assert_response :success
    assert_equal "first@example.com", session[:auth_email]

    get "#{new_user_session_path}/password", params: { email: "second@example.com" }
    assert_response :success
    assert_equal "second@example.com", session[:auth_email]
    assert_includes response.body, "second@example.com"
    refute_includes response.body, "first@example.com"
  end

  test "password sign in rejects a missing or invalid email query" do
    get "#{new_user_session_path}/password", params: { email: "not-an-email" }
    assert_redirected_to "#{new_user_session_path}/email"

    get "#{new_user_session_path}/password"
    assert_redirected_to "#{new_user_session_path}/email"
  end

  test "direct OTP sign in page renders email form without primary chooser" do
    get "#{new_user_session_path}/otp"

    assert_response :success
    assert_select "input[name='user[email]']"
    assert_select "button[type='submit']", text: "Send code"
    assert_select %(body[data-recording-studio-default-layout="true"])
    assert_top_weighted_auth_shell(response.body)
    refute_includes response.body, "Continue with password"
  end

  test "password login stays available when OTP is turned off" do
    original_otp = RecordingStudioUser.config.otp_enabled
    original_primary = RecordingStudioUser.config.primary_login_type
    RecordingStudioUser.config.primary_login_type = :email
    RecordingStudioUser.config.otp_enabled = false
    Rails.application.reload_routes!

    get new_user_session_path
    assert_response :success
    assert_select "h2", text: "Welcome back"
    assert_select "a[href='#{new_user_session_path}/email']", text: "Continue with email"

    get "#{new_user_session_path}/email"
    assert_select "button[type='submit']", text: "Continue"

    post new_user_session_path, params: { user: { email: "member@admin.com" } }
    assert_redirected_to "#{new_user_session_path}/password"

    get "#{new_user_session_path}/otp"
    assert_response :not_found

    get new_user_registration_path
    assert_response :success
    assert_select "a[href='#{new_user_registration_path}/email']", text: "Continue with email"

    get "#{new_user_registration_path}/email"
    assert_select "button[type='submit']", text: "Continue"

    get "#{new_user_registration_path}/otp"
    assert_response :not_found
  ensure
    RecordingStudioUser.config.otp_enabled = original_otp
    RecordingStudioUser.config.primary_login_type = original_primary
    Rails.application.reload_routes!
  end

  test "primary otp continue issues a code and opens verify" do
    original = RecordingStudioUser.config.primary_login_type
    RecordingStudioUser.config.primary_login_type = :otp

    post new_user_session_path, params: { user: { email: "otp@admin.com" } }

    assert_redirected_to verify_user_session_path
    assert_match(/eligible account/i, flash[:notice])
    follow_redirect!
    assert_response :success
    assert_select "input[name='code']"
    assert_includes response.body, "Enter your code"
  ensure
    RecordingStudioUser.config.primary_login_type = original
  end

  test "login title follows RecordingStudioUser.config.login_title" do
    RecordingStudioUser.config.login_title = "Sign in to Acme"

    get new_user_session_path

    assert_response :success
    assert_select "h2", text: "Sign in to Acme"
  ensure
    RecordingStudioUser.config.login_title = nil
  end

  test "dummy OmniAuth follows credentials and never enables OmniAuth test mode in the app" do
    source = File.read(Rails.root.join("config/initializers/recording_studio_user.rb"))
    initializer_paths = Dir[Rails.root.join("config/initializers/*.rb")]

    refute_includes source, "ENV["
    refute_includes source, "OMNIAUTH_TEST_MODE"
    refute_includes source, "OmniAuth.config.test_mode"
    initializer_paths.each do |path|
      contents = File.read(path)
      refute_includes contents, "OMNIAUTH_TEST_MODE"
      refute_includes contents, "OmniAuth.config.test_mode"
    end
    assert_includes source, "omniauth:"
  end

  def prepare_admin_site_root(name: "Admin")
    admin_user = User.find_or_initialize_by(email: "admin@admin.com")
    if admin_user.new_record?
      admin_user.password = admin_user.password_confirmation = "Password123!"
      admin_user.skip_confirmation!
      admin_user.save!
    end
    admin_root = AdminRoot.find_or_create_by!(name: name)
    admin_root_recording = RecordingStudio.create_root_recording!(admin_root)
    bootstrap_owner_access!(admin_user, admin_root_recording)
    [admin_root_recording, admin_user]
  end

  def attach_site_logo!(root_recording, actor, slot:)
    file = Rails.root.join("db/seeds/#{slot}-logo.png")
    assert file.exist?, "dummy seed #{slot} logo missing"
    File.open(file, "rb") do |io|
      RecordingStudioSiteSettings.update!(
        root_recording,
        name: "Studio",
        actor: actor,
        "#{slot}_logo_io": io,
        "#{slot}_logo_filename": "#{slot}-logo.png",
        "#{slot}_logo_content_type": "image/png"
      )
    end
  end
end
