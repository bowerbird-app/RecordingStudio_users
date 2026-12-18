# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class AdminInvitesTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    ActionMailer::Base.deliveries.clear
    @admin = create_user("admin-invite-#{SecureRandom.hex(4)}@example.com")
    @admin_root = AdminRoot.find_or_create_by!(name: "Admin")
    @admin_recording = RecordingStudio.create_root_recording!(@admin_root)
    @otp_enabled = RecordingStudioUser.config.otp_enabled
    @otp_login = RecordingStudioUser.config.otp_login_enabled
    @methods = RecordingStudioUser.config.registration_authentication_methods.dup
  end

  teardown do
    RecordingStudioUser.config.otp_enabled = @otp_enabled
    RecordingStudioUser.config.otp_login_enabled = @otp_login
    RecordingStudioUser.config.registration_authentication_methods = @methods
  end

  test "a site admin sees Invite user and a signed-in non-admin does not get the form" do
    sign_in @admin
    get recording_studio_users.new_admin_invite_path
    assert_response :forbidden

    post recording_studio_users.admin_invites_path, params: { invite: { email: "nope@example.com" } }
    assert_response :forbidden
    assert_nil User.find_by(email: "nope@example.com")
    assert_empty ActionMailer::Base.deliveries

    bootstrap_owner_access!(@admin, @admin_recording)
    get "/admin/screens/recording_studio_users"
    assert_response :success
    assert_includes response.body, "Invite user"

    get recording_studio_users.new_admin_invite_path
    assert_response :success
    assert_select "input[name='invite[email]']"
    assert_select "input[name='invite[first_name]']"
    assert_select "input[name='invite[last_name]']"
  end

  test "inviting a new email creates an unconfirmed user, stores the name, and sends the sign-in link" do
    sign_in_admin!
    email = "new-invite-#{SecureRandom.hex(4)}@example.com"
    events = []

    assert_difference -> { User.count }, 1 do
      with_admin_audit(events) do
        post recording_studio_users.admin_invites_path, params: {
          invite: { email: email, first_name: "Ada", last_name: "Lovelace" }
        }
      end
    end

    assert_redirected_to "/admin/screens/recording_studio_users"
    user = User.find_by!(email: email)
    assert_nil user.confirmed_at
    assert_equal "otp", user.registered_with
    assert_equal "", user.encrypted_password
    assert user.invited_at.present?
    assert_equal false, RecordingStudioUser.access_eligible?(user)
    pending = user.pending_profile_attributes
    assert_equal "Ada", pending["first_name"]
    assert_equal "Lovelace", pending["last_name"]

    mail = ActionMailer::Base.deliveries.last
    assert_equal [email], mail.to
    assert_equal I18n.t("recording_studio_user.invite.heading", app_name: RecordingStudioUser::AuthMailer.app_name), mail.subject
    assert_includes mail.body.encoded, "/users/sign_in"
    assert_includes mail.body.encoded, CGI.escape(email)
    refute_includes mail.body.encoded, "sign_in_token"
    assert_equal "performed", events.last.fetch(:outcome)
    assert_equal "recording_studio_user_invites", events.last.fetch(:resource_key)
    assert_equal "create", events.last.fetch(:action_key)
  end

  test "a confirmed email is rejected without a change or a mail" do
    sign_in_admin!
    user = create_user("kept-#{SecureRandom.hex(4)}@example.com")
    invited_at = user.invited_at
    updated_at = user.updated_at
    events = []

    assert_no_difference -> { ActionMailer::Base.deliveries.size } do
      with_admin_audit(events) do
        post recording_studio_users.admin_invites_path, params: { invite: { email: user.email, first_name: "Nope" } }
      end
    end

    assert_response :unprocessable_entity
    assert_includes response.body, "already has an account"
    user.reload
    assert_nil user.invited_at
    assert_equal updated_at.to_i, user.updated_at.to_i
    assert_equal "validation_failed", events.last.fetch(:outcome)
  end

  test "an existing unconfirmed email is reused, restamped, and emailed again" do
    sign_in_admin!
    email = "again-#{SecureRandom.hex(4)}@example.com"
    user = RecordingStudioUser.create_unconfirmed_user!(email: email)
    user.update!(invited_at: 3.days.ago, pending_profile_attributes: { "first_name" => "Old", "last_name" => "Name" })
    first_stamp = user.invited_at

    assert_no_difference -> { User.count } do
      post recording_studio_users.admin_invites_path, params: {
        invite: { email: email.upcase, first_name: "New", last_name: "Name" }
      }
    end

    assert_redirected_to "/admin/screens/recording_studio_users"
    user.reload
    assert user.invited_at > first_stamp
    assert_nil user.confirmed_at
    assert_equal "New", user.pending_profile_attributes["first_name"]
    assert_equal 1, ActionMailer::Base.deliveries.size

    ActionMailer::Base.deliveries.clear
    post recording_studio_users.admin_invites_path, params: { invite: { email: email } }
    user.reload
    assert_equal "New", user.pending_profile_attributes["first_name"]
    assert_equal 1, ActionMailer::Base.deliveries.size
  end

  test "otp sign-in off tells the admin and creates nothing" do
    sign_in_admin!
    RecordingStudioUser.config.registration_authentication_methods = [:password]
    RecordingStudioUser.config.otp_login_enabled = false
    email = "closed-#{SecureRandom.hex(4)}@example.com"

    get recording_studio_users.new_admin_invite_path
    assert_response :success
    assert_includes response.body, I18n.t("recording_studio_user.admin.invites.otp_required")

    assert_no_difference -> { User.count } do
      post recording_studio_users.admin_invites_path, params: { invite: { email: email } }
    end
    assert_response :unprocessable_entity
    assert_empty ActionMailer::Base.deliveries
  end

  private

  def sign_in_admin!
    sign_in @admin
    bootstrap_owner_access!(@admin, @admin_recording)
  end

  def with_admin_audit(events)
    callback = lambda { |_name, _start, _finish, _id, payload| events << payload }
    ActiveSupport::Notifications.subscribed(callback, RecordingStudioAdmin::AdminActionAudit::NOTIFICATION_NAME) do
      yield
    end
  end

  def create_user(email)
    User.create!(
      email: email,
      password: "Password123!",
      password_confirmation: "Password123!",
      registered_with: "password",
      confirmed_at: Time.current
    )
  end
end
