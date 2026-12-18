# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class InviteOtpSignInTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  setup do
    ActionMailer::Base.deliveries.clear
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    @config = RecordingStudioUser.config
    @otp_registration = @config.otp_registration_enabled
    @methods = @config.registration_authentication_methods.dup
    @primary = @config.primary_login_type
    @config.primary_login_type = :email
    @config.otp_registration_enabled = false
    @config.registration_authentication_methods = [:password]
    Rails.application.reload_routes!
    @admin = User.create!(
      email: "invite-admin-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      password_confirmation: "Password123!",
      registered_with: "password",
      confirmed_at: Time.current
    )
    recording = RecordingStudio.create_root_recording!(AdminRoot.find_or_create_by!(name: "Admin"))
    bootstrap_owner_access!(@admin, recording)
  end

  teardown do
    @config.otp_registration_enabled = @otp_registration
    @config.registration_authentication_methods = @methods
    @config.primary_login_type = @primary
    Rails.application.reload_routes!
  end

  test "an invited user confirms with a sign-in code while public registration is closed" do
    email = "invited-#{SecureRandom.hex(4)}@example.com"
    sign_in @admin
    post recording_studio_users.admin_invites_path, params: {
      invite: { email: email, first_name: "Grace", last_name: "Hopper" }
    }
    sign_out @admin
    user = User.find_by!(email: email)
    assert_nil user.confirmed_at

    events = []
    callback = lambda { |_name, _start, _finish, _id, payload| events << payload }
    ActiveSupport::Notifications.subscribed(callback, RecordingStudioUser::RegistrationCompleted::EVENT) do
      post "/users/sign_in/otp", params: { user: { email: email } }
      assert_redirected_to "/users/sign_in/verify"
      code = registration_code(user)
      post "/users/sign_in/verify", params: { code: code }
    end

    assert_redirected_to root_path
    user.reload
    assert user.confirmed?
    assert user.remember_created_at.present?
    assert cookies["remember_user_token"].present?
    profile = RecordingStudioUser.profile_for(user)
    assert_equal "Grace", profile.first_name
    assert_equal "Hopper", profile.last_name
    recording = RecordingStudioUser.profile_recording_for(user)
    assert RecordingStudioUser::ProfileAccess.authorized?(user, recording, role: :admin)
    assert_equal :otp, events.last.fetch(:method)
    assert_equal user.id, events.last.fetch(:user_id)

    get recording_studio_users.profile_path
    assert_response :success
  end

  test "a new email stays blocked when registration is off and the notice does not name it" do
    email = "stranger-#{SecureRandom.hex(4)}@example.com"

    assert_no_difference -> { User.count } do
      assert_no_difference -> { ActionMailer::Base.deliveries.size } do
        post "#{new_user_session_path}/otp", params: { user: { email: email } }
      end
    end

    assert_redirected_to verify_user_session_path
    assert_equal I18n.t("recording_studio_user.auth.eligible_code_sent"), flash[:notice]
    follow_redirect!
    refute_includes response.body, email
    assert_nil User.find_by(email: email)

    assert_no_difference -> { User.count } do
      post recording_studio_user_otp_start_path, params: { email: email }
    end
    assert_nil User.find_by(email: email)
  end

  test "sign-in keeps a safe email in the field and drops an unsafe one" do
    email = "prefill-#{SecureRandom.hex(4)}@example.com"
    get "#{new_user_session_path}/email", params: { email: email }
    assert_response :success
    assert_select "input[name='user[email]'][value=?]", email

    get "#{new_user_session_path}/email", params: { email: "not an email" }
    assert_response :success
    assert_select "input[name='user[email]'][value=?]", "not an email", count: 0
    refute_includes response.body, "not an email"
  end

  test "cleanup keeps a resent invite and deletes one whose invited_at is old" do
    require "rake"
    Rails.application.load_tasks unless Rake::Task.task_defined?("recording_studio_user:cleanup_otp")
    fresh = RecordingStudioUser.create_unconfirmed_user!(email: "fresh-invite-#{SecureRandom.hex(4)}@example.com")
    stale = RecordingStudioUser.create_unconfirmed_user!(email: "stale-invite-#{SecureRandom.hex(4)}@example.com")
    plain = RecordingStudioUser.create_unconfirmed_user!(email: "plain-old-#{SecureRandom.hex(4)}@example.com")
    fresh.update_columns(created_at: 8.days.ago, invited_at: Time.current)
    stale.update_columns(created_at: 8.days.ago, invited_at: 8.days.ago)
    plain.update_columns(created_at: 8.days.ago, invited_at: nil)

    Rake::Task["recording_studio_user:cleanup_otp"].invoke

    assert User.exists?(fresh.id)
    refute User.exists?(stale.id)
    refute User.exists?(plain.id)
  ensure
    Rake::Task["recording_studio_user:cleanup_otp"].reenable
  end

  private

  def registration_code(user)
    RecordingStudioUser::OtpChallenge.where(user: user, purpose: "registration", consumed_at: nil, revoked_at: nil)
                                     .order(created_at: :desc)
                                     .first!
                                     .decrypt_delivery_code!
  end
end
