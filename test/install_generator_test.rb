# frozen_string_literal: true

require "test_helper"
require "generators/recording_studio_user/install/install_generator"

class InstallGeneratorTest < Minitest::Test
  def test_initializer_documents_route_load_timing
    initializer = File.read(
      File.expand_path(
        "../lib/generators/recording_studio_user/install/templates/recording_studio_user_initializer.rb", __dir__
      )
    )

    assert_includes initializer, "Route configuration must load before Rails draws routes."
    assert_includes initializer, "additional_profile_attributes"
    assert_includes initializer, ":locale is allowlisted by default"
    assert_includes initializer, "config.additional_profile_attributes |= [:nickname]"
    refute_includes initializer, "config.additional_profile_attributes = []"
    assert_includes initializer, "require_password_confirmation"
    assert_includes initializer, "remember_me_on_sign_in"
    assert_includes initializer, "config.force_ssl = true"
    assert_includes initializer, "config.login_title"
    assert_includes initializer, "config.sign_up_variants"
    assert_includes initializer, "primary_login_type"
    assert_includes initializer, "config.auth_logo"
    assert_includes initializer, "config.auth_body_start_partial"
    assert_includes initializer, "config.signup_notice_partials"
    assert_includes initializer, "omniauth_providers"
    assert_includes initializer, "omniauth_create_account"
    assert_includes initializer, "recording_studio_user/omniauth_callbacks"
    assert_includes initializer, "recording_studio_user/auth/confirmations"
    assert_includes initializer, "recording_studio_user_auth_for"
    assert_includes initializer, "omniauth:"
    assert_includes initializer, "otp_enabled"
    assert_includes initializer, "config.email_change_enabled = false"
    assert_includes initializer, "config.password_change_enabled = false"
    assert_includes initializer, "after_registration"
    assert_includes initializer, "config.after_auth_path"
    assert_includes initializer, "google_oauth2:"
    assert_includes initializer, "microsoft_graph:"
    assert_includes initializer, "client_id: your-google-client-id"
    refute_includes initializer, "ENV["
    refute_includes initializer, "OMNIAUTH_TEST_MODE"
    assert_includes initializer, 'config.mount_path = "/recording_studio_users"'
    assert_includes initializer, 'config.profile_route_path = "profile"'
    assert_includes initializer, 'config.admin_route_path = "admin"'
    assert_includes initializer, "config.impersonation_enabled = false"
    assert_includes initializer, "recording_studio_user_impersonation_banner"
    assert_includes initializer, "on_impersonation_start"
  end

  def test_generator_source_does_not_create_users_or_devise
    generator = File.read(
      File.expand_path("../lib/generators/recording_studio_user/install/install_generator.rb", __dir__)
    )

    refute_includes generator, "rails generate devise"
    refute_includes generator, "create_table :users"
    refute_includes generator, "generate :model"
    refute_includes generator, "invoke \"recording_studio_user:admin\""
    assert_includes generator, "as: :recording_studio_users"
    assert_includes generator, "recording_studio_user_auth_for"
    assert_includes generator, "recording_studio_user:migrations"
    assert_includes generator, "Accessible and"
    assert_includes generator, "Attachable on Profile"
    assert_includes generator, "bootstrap_owner_access!"
    assert_includes generator, "recording_studio_attachable:install"
    assert_includes generator, "gem login chrome"
    assert_includes generator, "recording_studio_user"
    assert_includes generator, "flatpack"
    refute_includes generator, "access_management_authorizer"
    refute_includes generator, "AccessCreationContext"
  end
end
