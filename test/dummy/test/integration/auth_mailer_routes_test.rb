# frozen_string_literal: true

require "test_helper"

class AuthMailerRoutesTest < ActionDispatch::IntegrationTest
  setup do
    @config = RecordingStudioUser.config
    @originals = {
      otp_enabled: @config.otp_enabled,
      otp_registration_enabled: @config.otp_registration_enabled,
      otp_login_enabled: @config.otp_login_enabled,
      primary_login_type: @config.primary_login_type,
      registration_authentication_methods: @config.registration_authentication_methods.dup
    }
    ActionMailer::Base.deliveries.clear
  end

  teardown do
    @config.otp_enabled = @originals[:otp_enabled]
    @config.otp_login_enabled = @originals[:otp_login_enabled]
    @config.otp_registration_enabled = @originals[:otp_registration_enabled]
    @config.registration_authentication_methods = @originals[:registration_authentication_methods]
    @config.primary_login_type = @originals[:primary_login_type]
    Rails.application.reload_routes!
  end

  test "disabled OTP routes send nothing" do
    @config.primary_login_type = :email
    @config.otp_enabled = false
    Rails.application.reload_routes!
    email = "disabled-route-#{SecureRandom.hex(4)}@example.com"

    post "/users/sign_in/otp", params: { user: { email: email } }
    assert_response :not_found
    post "/users/sign_up/otp", params: { user: { email: email } }
    assert_response :not_found

    assert_empty ActionMailer::Base.deliveries
    assert_nil User.find_by(email: email)
  end
end
