# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class NotificationsHostTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = password_test_user("notifications-host@example.com")
    sign_in @user
  end

  test "home debug chrome links to notifications inbox settings and push devices" do
    get "/"

    assert_response :success
    assert_includes response.body, "/notifications/notifications"
    assert_includes response.body, "/notifications/settings"
    assert_includes response.body, "/notifications/push/devices"
    assert_includes response.body, "recording-studio-notifications--notification-polling"
    assert_match(/Notification settings/, response.body)
    assert_match(/Push devices/, response.body)
  end

  test "signed-in user can open the notifications inbox" do
    RecordingStudioNotifications.notify(
      notification_type: :generic,
      recipient: @user,
      title_key: "dummy.notifications.inbox_check.title",
      body_key: "dummy.notifications.inbox_check.body",
      url: "/",
      channels: [:in_app],
      idempotency_key: "dummy-inbox-check-#{@user.id}"
    )

    get "/notifications/notifications"

    assert_response :success
    assert_includes response.body, "Inbox check"
  end

  test "signed-in user can open notification settings" do
    get "/notifications/settings"

    assert_response :success
    assert_includes response.body, "Sign-in lockout"
    refute_includes response.body, "Registration code"
    refute_includes response.body, "Login code"
    refute_includes response.body, "Sign-in link"
  end

  test "signed-in user can open push devices" do
    get "/notifications/push/devices"

    assert_response :success
    assert_includes response.body, "Connected devices"
    assert_includes response.body, "Firebase is not configured yet"
  end

  private

  def password_test_user(email)
    user = User.find_or_initialize_by(email: email)
    user.password = "Password123!"
    user.password_confirmation = "Password123!"
    user.registered_with = "password"
    user.skip_confirmation! if user.respond_to?(:skip_confirmation!) && !user.confirmed?
    user.save!
    accept_pending_live_terms!(user)
    user
  end
end
