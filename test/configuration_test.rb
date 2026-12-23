# frozen_string_literal: true

require "test_helper"

class ConfigurationTest < Minitest::Test
  def setup
    @configuration = RecordingStudioUser::Configuration.new
  end

  def test_defaults_match_the_public_mount_contract
    assert_equal "User", @configuration.user_class_name
    assert_equal "/recording_studio_users", @configuration.mount_path
    assert_equal "profile", @configuration.profile_route_path
    assert_equal "admin", @configuration.admin_route_path
    assert_nil @configuration.layout
    assert_equal %i[locale], @configuration.additional_profile_attributes
    refute @configuration.require_password_confirmation
    refute_predicate @configuration, :require_password_confirmation?
    assert @configuration.remember_me_on_sign_in
    assert_predicate @configuration, :remember_me_on_sign_in?
    assert_equal "Welcome back", @configuration.login_title
    assert_equal :email, @configuration.primary_login_type
    assert_predicate @configuration, :primary_login_type_email?
    refute_predicate @configuration, :primary_login_type_otp?
    assert_equal :square, @configuration.auth_logo
    assert_predicate @configuration, :auth_logo_square?
    refute_predicate @configuration, :auth_logo_wide?
    assert_nil @configuration.auth_body_start_partial
    assert_empty @configuration.signup_notice_partials
    assert_empty @configuration.omniauth_providers
    assert_predicate @configuration, :omniauth_create_account?
    refute_predicate @configuration, :omniauth_configured?
    assert_nil @configuration.after_auth_path
    assert_empty @configuration.after_registration_hooks
    assert_empty @configuration.popup_opener_origins
    assert_empty @configuration.sign_up_variants
    assert_equal 10, @configuration.otp_lockout_max_failures
    assert_equal 1.hour, @configuration.otp_lockout_window
    assert_equal 1.hour, @configuration.otp_lockout_duration
    assert_equal 10, @configuration.password_lockout_max_failures
    assert_equal 1.hour, @configuration.password_lockout_window
    assert_equal 1.hour, @configuration.password_lockout_duration
    assert_equal 5, @configuration.password_sign_in_email_limit
    assert_equal 10, @configuration.password_sign_in_ip_limit
    assert_equal 3.minutes, @configuration.password_sign_in_period
    assert_equal 3, @configuration.password_reset_email_limit
    assert_equal 10, @configuration.password_reset_ip_limit
    assert_equal 15.minutes, @configuration.password_reset_period
    assert_equal 12, @configuration.minimum_password_length
    refute @configuration.profile_phone_enabled
    refute_predicate @configuration, :profile_phone_enabled?
    refute @configuration.impersonation_enabled
    refute_predicate @configuration, :impersonation_enabled?
    refute @configuration.headless_registration_enabled
    refute_predicate @configuration, :headless_registration_enabled?
    refute_predicate @configuration, :headless_registration_active?
    assert_equal "/", @configuration.after_impersonate_path
    assert_match %r{\A/}, @configuration.after_stop_impersonating_path
    assert_nil @configuration.on_impersonation_start
    assert_nil @configuration.on_impersonation_stop
  end

  def test_headless_registration_stays_off_until_otp_registration_is_on
    refute_predicate @configuration, :headless_registration_active?

    @configuration.headless_registration_enabled = true
    refute_predicate @configuration, :headless_registration_active?

    @configuration.otp_enabled = true
    assert_predicate @configuration, :headless_registration_active?

    @configuration.otp_registration_enabled = false
    refute_predicate @configuration, :headless_registration_active?
  end

  def test_impersonation_enabled_casts_booleans
    @configuration.impersonation_enabled = "true"
    assert_predicate @configuration, :impersonation_enabled?

    @configuration.impersonation_enabled = "0"
    refute_predicate @configuration, :impersonation_enabled?
  end

  def test_impersonation_paths_accept_internal_paths_and_callables
    destination = ->(person, controller) { [person, controller] }
    @configuration.after_impersonate_path = "/workspace"
    @configuration.after_stop_impersonating_path = destination

    assert_equal "/workspace", @configuration.after_impersonate_path
    assert_equal destination, @configuration.after_stop_impersonating_path
  end

  def test_impersonation_paths_reject_external_urls
    assert_raises(ArgumentError) { @configuration.after_impersonate_path = "https://evil.example/phish" }
    assert_raises(ArgumentError) { @configuration.after_stop_impersonating_path = "//evil.example" }
    assert_equal "/", @configuration.after_impersonate_path
  end

  def test_impersonation_hooks_must_be_callable
    hook = ->(true_user:, impersonated_user:, controller:) { [true_user, impersonated_user, controller] }
    @configuration.on_impersonation_start = hook
    @configuration.on_impersonation_stop = nil

    assert_equal hook, @configuration.on_impersonation_start
    assert_nil @configuration.on_impersonation_stop
    assert_raises(ArgumentError) { @configuration.on_impersonation_start = "AdminAuditLog" }
  end

  def test_profile_phone_enabled_casts_booleans
    @configuration.profile_phone_enabled = "true"
    assert_predicate @configuration, :profile_phone_enabled?

    @configuration.profile_phone_enabled = "0"
    refute_predicate @configuration, :profile_phone_enabled?
  end

  def test_after_registration_accepts_callable_and_string_and_allows_multiple
    first = ->(user:, method:) {}
    @configuration.after_registration(first)
    @configuration.after_registration("Host::AfterRegistration")
    @configuration.after_registration { |user:, method:| [user, method] }

    assert_equal 3, @configuration.after_registration_hooks.size
    assert_equal first, @configuration.after_registration_hooks.first
    assert_equal "Host::AfterRegistration", @configuration.after_registration_hooks[1]
    assert_kind_of Proc, @configuration.after_registration_hooks.last
  end

  def test_after_registration_rejects_blank_and_non_callables
    assert_raises(ArgumentError) { @configuration.after_registration(nil) }
    assert_raises(ArgumentError) { @configuration.after_registration(42) }
    assert_empty @configuration.after_registration_hooks
  end

  def test_password_limits_and_minimum_length_must_be_positive
    @configuration.password_sign_in_email_limit = "8"
    @configuration.minimum_password_length = 16
    @configuration.password_sign_in_period = 2.minutes

    assert_equal 8, @configuration.password_sign_in_email_limit
    assert_equal 16, @configuration.minimum_password_length
    assert_equal 2.minutes, @configuration.password_sign_in_period
    assert_raises(ArgumentError) { @configuration.password_reset_ip_limit = 0 }
    assert_equal 10, @configuration.password_reset_ip_limit
    assert_raises(ArgumentError) { @configuration.minimum_password_length = -1 }
    assert_equal 16, @configuration.minimum_password_length
  end

  def test_require_password_confirmation_casts_like_other_flags
    @configuration.require_password_confirmation = true
    assert_predicate @configuration, :require_password_confirmation?

    @configuration.require_password_confirmation = "false"
    refute_predicate @configuration, :require_password_confirmation?
  end

  def test_login_title_defaults_and_rejects_blank
    @configuration.login_title = "Sign in to Acme"
    assert_equal "Sign in to Acme", @configuration.login_title

    @configuration.login_title = "  "
    I18n.with_locale(:en) { assert_equal "Welcome back", @configuration.login_title }
  end

  def test_omniauth_flags_and_providers
    @configuration.omniauth_create_account = false
    refute_predicate @configuration, :omniauth_create_account?

    @configuration.omniauth_create_account = "true"
    assert_predicate @configuration, :omniauth_create_account?

    @configuration.omniauth_providers = {
      "google_oauth2" => { "client_id" => "id", "client_secret" => "secret" },
      "microsoft_graph" => { "client_id" => "", "client_secret" => "secret" }
    }

    assert_equal(
      { google_oauth2: { client_id: "id", client_secret: "secret" } },
      @configuration.omniauth_providers
    )
    assert_predicate @configuration, :omniauth_configured?
    assert @configuration.omniauth_provider_configured?(:google_oauth2)
    refute @configuration.omniauth_provider_configured?(:microsoft_graph)
    refute @configuration.omniauth_provider_configured?(:apple)
  end

  def test_normalizes_configured_paths
    @configuration.mount_path = "account/"
    @configuration.profile_route_path = "/me/"
    @configuration.admin_route_path = "/user-reporting/"

    assert_equal "/account", @configuration.mount_path
    assert_equal "me", @configuration.profile_route_path
    assert_equal "user-reporting", @configuration.admin_route_path
  end

  def test_rejects_invalid_paths_and_protected_attributes
    assert_raises(ArgumentError) { @configuration.mount_path = "" }
    assert_raises(ArgumentError) { @configuration.profile_route_path = "../profile" }
    assert_raises(ArgumentError) { @configuration.admin_route_path = "admin//users" }
    assert_raises(ArgumentError) { @configuration.additional_profile_attributes = [:email] }
    assert_raises(ArgumentError) { @configuration.additional_profile_attributes = [:remember_token] }
  end

  def test_allows_safe_additional_attributes
    @configuration.additional_profile_attributes = ["locale", :locale, "preferred_name"]

    assert_equal %i[locale preferred_name], @configuration.additional_profile_attributes
  end

  def test_password_change_is_off_until_the_host_enables_it
    fresh = RecordingStudioUser::Configuration.new

    assert_equal false, fresh.password_change_enabled
    refute_predicate fresh, :password_change_enabled?

    fresh.password_change_enabled = true
    assert_predicate fresh, :password_change_enabled?
    assert_equal true, fresh.password_change_enabled

    fresh.password_change_enabled = "false"
    refute_predicate fresh, :password_change_enabled?
  end

  def test_email_change_is_off_until_the_host_enables_it
    fresh = RecordingStudioUser::Configuration.new

    assert_equal false, fresh.email_change_enabled
    refute_predicate fresh, :email_change_enabled?

    fresh.email_change_enabled = true
    assert_predicate fresh, :email_change_enabled?
    assert_equal true, fresh.email_change_enabled
  end

  def test_otp_defaults_and_validation
    assert_equal false, @configuration.otp_enabled
    assert @configuration.otp_login_enabled?
    assert @configuration.otp_registration_enabled?
    assert_equal %i[password otp], @configuration.registration_authentication_methods
    assert_equal 10.minutes, @configuration.otp_expires_in
    assert_equal 5, @configuration.otp_max_attempts
    assert_equal 10, @configuration.otp_lockout_max_failures
    assert_equal 1.hour, @configuration.otp_lockout_window
    assert_equal 1.hour, @configuration.otp_lockout_duration
    assert_equal 60.seconds, @configuration.otp_resend_cooldown
    assert_equal 7.days, @configuration.unconfirmed_user_retention
  end

  def test_mail_from_defaults_to_nil_and_rejects_line_breaks
    assert_nil @configuration.mail_from

    @configuration.mail_from = "  People <people@example.com>  "
    assert_equal "People <people@example.com>", @configuration.mail_from

    @configuration.mail_from = "  "
    assert_nil @configuration.mail_from

    @configuration.mail_from = nil
    assert_nil @configuration.mail_from

    @configuration.mail_from = "People <people@example.com>"
    assert_raises(ArgumentError) { @configuration.mail_from = "people@example.com\nBcc: other@example.com" }
    assert_raises(ArgumentError) { @configuration.mail_from = "people@example.com\r" }
    assert_equal "People <people@example.com>", @configuration.mail_from
  end

  def test_auth_body_start_partial_defaults_to_nil_and_strips_blank
    assert_nil @configuration.auth_body_start_partial

    @configuration.auth_body_start_partial = " shared/views_tracking "
    assert_equal "shared/views_tracking", @configuration.auth_body_start_partial

    @configuration.auth_body_start_partial = "  "
    assert_nil @configuration.auth_body_start_partial
  end

  def test_signup_notice_partials_default_empty_and_strip_blanks
    assert_empty @configuration.signup_notice_partials

    @configuration.signup_notice_partials = [" shared/signup_notice ", "", nil, "shared/other"]
    assert_equal ["shared/signup_notice", "shared/other"], @configuration.signup_notice_partials

    @configuration.signup_notice_partials = "shared/one"
    assert_equal ["shared/one"], @configuration.signup_notice_partials

    @configuration.signup_notice_partials = nil
    assert_empty @configuration.signup_notice_partials
  end

  def test_auth_logo_defaults_to_square
    assert_equal :square, @configuration.auth_logo
    assert_predicate @configuration, :auth_logo_square?
    refute_predicate @configuration, :auth_logo_wide?
  end

  def test_auth_logo_accepts_wide
    @configuration.auth_logo = :wide
    assert_equal :wide, @configuration.auth_logo
    assert_predicate @configuration, :auth_logo_wide?
    refute_predicate @configuration, :auth_logo_square?

    @configuration.auth_logo = "square"
    assert_predicate @configuration, :auth_logo_square?
  end

  def test_auth_logo_rejects_invalid_values
    @configuration.auth_logo = :wide
    error = assert_raises(ArgumentError) { @configuration.auth_logo = :banner }
    assert_equal "auth_logo must be :square or :wide", error.message
    assert_equal :wide, @configuration.auth_logo
  end

  def test_primary_login_type_email_and_otp
    @configuration.primary_login_type = :email
    assert_predicate @configuration, :primary_login_type_email?

    assert_raises(ArgumentError) { @configuration.primary_login_type = :otp }

    @configuration.otp_enabled = true
    @configuration.primary_login_type = :otp
    assert_predicate @configuration, :primary_login_type_otp?

    assert_raises(ArgumentError) { @configuration.primary_login_type = :sms }
    assert_raises(ArgumentError) { @configuration.otp_enabled = false }
  end

  def test_primary_login_type_otp_requires_login_and_registration_flags
    @configuration.otp_enabled = true
    @configuration.otp_registration_enabled = false
    assert_raises(ArgumentError) { @configuration.primary_login_type = :otp }

    @configuration.otp_registration_enabled = true
    @configuration.registration_authentication_methods = %i[password]
    @configuration.otp_login_enabled = false
    assert_raises(ArgumentError) { @configuration.primary_login_type = :otp }

    @configuration.otp_login_enabled = true
    assert_raises(ArgumentError) { @configuration.primary_login_type = :otp }

    @configuration.registration_authentication_methods = %i[password otp]
    @configuration.primary_login_type = :otp
    assert_predicate @configuration, :primary_login_type_otp?
  end

  def test_otp_login_disabled_with_otp_registration_raises
    assert_raises(ArgumentError) { @configuration.otp_login_enabled = false }

    fresh = RecordingStudioUser::Configuration.new
    fresh.registration_authentication_methods = %i[password]
    fresh.otp_login_enabled = false
    assert_raises(ArgumentError) { fresh.registration_authentication_methods = %i[otp] }
  end

  def test_invalid_registration_authentication_methods_raise
    assert_raises(ArgumentError) { @configuration.registration_authentication_methods = %i[sms] }
  end

  def test_non_positive_otp_settings_raise
    assert_raises(ArgumentError) { @configuration.otp_expires_in = 0 }
    assert_raises(ArgumentError) { @configuration.otp_max_attempts = 0 }
    assert_raises(ArgumentError) { @configuration.otp_lockout_max_failures = 0 }
    assert_raises(ArgumentError) { @configuration.otp_lockout_window = 0 }
    assert_raises(ArgumentError) { @configuration.otp_lockout_duration = 0 }
    assert_raises(ArgumentError) { @configuration.password_lockout_max_failures = 0 }
    assert_raises(ArgumentError) { @configuration.password_lockout_window = 0 }
    assert_raises(ArgumentError) { @configuration.password_lockout_duration = 0 }
    assert_raises(ArgumentError) { @configuration.otp_resend_cooldown = 0 }
    assert_raises(ArgumentError) { @configuration.unconfirmed_user_retention = 0 }
  end

  def test_layout_accepts_nil_false_a_name_and_a_keyword_callable
    assert_nil @configuration.layout

    @configuration.layout = nil
    assert_nil @configuration.layout

    @configuration.layout = false
    assert_equal false, @configuration.layout

    @configuration.layout = "application"
    assert_equal "application", @configuration.layout

    callable = ->(controller:) { controller && "application" }
    @configuration.layout = callable
    assert_equal callable, @configuration.layout
  end

  def test_layout_rejects_invalid_values
    assert_raises(ArgumentError) { @configuration.layout = 1 }
    assert_raises(ArgumentError) { @configuration.layout = "  " }
    assert_raises(ArgumentError) { @configuration.layout = ->(controller) { controller && "application" } }
  end

  def test_popup_opener_origins_are_http_origins_or_left_unchanged
    @configuration.popup_opener_origins = ["https://embed.example", "http://localhost:3000"]

    assert_equal ["https://embed.example", "http://localhost:3000"], @configuration.popup_opener_origins
    assert_raises(ArgumentError) { @configuration.popup_opener_origins = ["*"] }
    assert_raises(ArgumentError) { @configuration.popup_opener_origins = ["https://evil.com/phish"] }
    assert_equal ["https://embed.example", "http://localhost:3000"], @configuration.popup_opener_origins
  end

  def test_password_registration_confirmation_setting_raises
    error = assert_raises(ArgumentError) do
      @configuration.password_registration_confirmation = :existing_policy
    end

    assert_match(/has been removed/, error.message)
    assert_raises(ArgumentError) { @configuration.password_registration_confirmation = :required }
  end

  def test_password_sign_in_fallback_requires_otp_primary_and_password_change
    refute_predicate @configuration, :password_sign_in_fallback_allowed?

    @configuration.otp_enabled = true
    @configuration.primary_login_type = :otp
    refute_predicate @configuration, :password_sign_in_fallback_allowed?

    @configuration.password_change_enabled = true
    assert_predicate @configuration, :password_sign_in_fallback_allowed?

    @configuration.primary_login_type = :email
    refute_predicate @configuration, :password_sign_in_fallback_allowed?
  end

  def test_password_registration_follows_primary_login_and_methods
    assert_predicate @configuration, :password_registration_allowed?

    @configuration.otp_enabled = true
    @configuration.otp_login_enabled = true
    @configuration.otp_registration_enabled = true
    @configuration.primary_login_type = :otp
    refute_predicate @configuration, :password_registration_allowed?

    @configuration.primary_login_type = :email
    @configuration.registration_authentication_methods = %i[otp]
    refute_predicate @configuration, :password_registration_allowed?

    @configuration.registration_authentication_methods = %i[password]
    assert_predicate @configuration, :password_registration_allowed?
  end

  def test_public_user_creation_does_not_confirm_unless_asked
    source = File.read(File.expand_path("../lib/recording_studio_user/directory.rb", __dir__))

    assert_includes source, "confirm: false"
    refute_includes source, "existing_policy"
    refute_includes source, "skip_confirmation_for_password_account"
  end

  def test_sign_up_variants_translate_a_registered_name
    I18n.backend.store_translations(
      :en,
      my_app: { signup: { trial: { title: "Start your trial", subtitle: "Fourteen days, on us." } } }
    )
    @configuration.sign_up_variants = {
      trial: { title: "my_app.signup.trial.title", subtitle: "my_app.signup.trial.subtitle" }
    }

    assert_equal(
      { trial: { title: "my_app.signup.trial.title", subtitle: "my_app.signup.trial.subtitle" } },
      @configuration.sign_up_variants
    )
    assert_equal "trial", @configuration.sign_up_variant_name(:trial)
    assert_equal "trial", @configuration.sign_up_variant_name("trial")
    assert_nil @configuration.sign_up_variant_name("Start your trial")
    assert_equal(
      { title: "Start your trial", subtitle: "Fourteen days, on us." },
      @configuration.sign_up_heading("trial")
    )

    @configuration.sign_up_variants = { trial: { title: "my_app.signup.trial.title" } }
    assert_equal({ title: "Start your trial", subtitle: nil }, @configuration.sign_up_heading(:trial))

    @configuration.sign_up_variants = { bare: { title: "my_app.signup.missing.title" } }
    assert_equal({ title: "Sign up", subtitle: nil }, @configuration.sign_up_heading("bare"))
    assert_equal({ title: "Sign up", subtitle: nil }, @configuration.sign_up_heading(nil))
  end

  def test_sign_up_variants_reject_free_text
    assert_raises(ArgumentError) do
      @configuration.sign_up_variants = { trial: { title: "Start your trial" } }
    end
    assert_empty @configuration.sign_up_variants

    assert_raises(ArgumentError) do
      @configuration.sign_up_variants = { "Start here" => { title: "my_app.signup.trial.title" } }
    end
    assert_raises(ArgumentError) do
      @configuration.sign_up_variants = { trial: { heading: "my_app.signup.trial.title" } }
    end
    assert_raises(ArgumentError) { @configuration.sign_up_variants = "trial" }
  end

  def test_mounted_admin_path_uses_configured_paths
    original_config = RecordingStudioUser.config
    RecordingStudioUser.instance_variable_set(:@config, @configuration)
    @configuration.mount_path = "/account"
    @configuration.admin_route_path = "user-reporting"

    assert_equal "/account/user-reporting", RecordingStudioUser.mounted_admin_path
  ensure
    RecordingStudioUser.instance_variable_set(:@config, original_config)
  end
end
