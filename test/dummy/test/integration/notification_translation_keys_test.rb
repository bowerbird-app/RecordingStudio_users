# frozen_string_literal: true

require "test_helper"
require "recording_studio_notifications/test_helpers"

class NotificationTranslationKeysTest < ActiveSupport::TestCase
  include RecordingStudioNotifications::TestHelpers

  setup do
    @user = User.find_or_initialize_by(email: "notification-keys@example.com")
    @user.password = "Password123!"
    @user.password_confirmation = "Password123!"
    @user.registered_with = "password"
    @user.skip_confirmation! if @user.respond_to?(:skip_confirmation!) && !@user.confirmed?
    @user.save!
  end

  test "registered notification types resolve in English" do
    assert_notification_types_valid(locales: [:en])
  end

  test "lockout notices are two email types" do
    %i[otp password].each do |kind|
      type = RecordingStudioNotifications.notification_types.fetch(:"sign_in_lockout_#{kind}")
      assert_equal "recording_studio_user.auth.lockout.#{kind}.label", type.label_key
      assert_equal "recording_studio_user.auth.lockout.#{kind}.title", type.title_key
      assert_equal "recording_studio_user.auth.lockout.#{kind}.body", type.body_key
      assert_equal "recording_studio_user.auth.lockout.#{kind}.trigger", type.trigger_key
      assert_equal [], type.params
      assert_includes type.required_channels, :email
      assert_equal I18n.t(type.label_key), type.localized_label
    end

    assert_raises(KeyError) { RecordingStudioNotifications.notification_types.fetch(:sign_in_lockout) }
    %i[registration_otp login_otp sign_in_link sign_in_lockout].each do |key|
      refute RecordingStudioNotifications.delivery_payload_resolvers.registered?(key)
    end
  end

  test "caller supplied title keys are rejected" do
    assert_raises(ArgumentError) do
      RecordingStudioNotifications.notify(
        notification_type: :generic,
        recipient: @user,
        title_key: "dummy.notifications.welcome.title",
        channels: [:in_app],
        idempotency_key: "caller-title-#{SecureRandom.hex(4)}"
      )
    end
  end

  test "a generic notice uses the registered welcome title" do
    notification = RecordingStudioNotifications.notify(
      notification_type: :generic,
      recipient: @user,
      channels: [:in_app],
      idempotency_key: "welcome-#{SecureRandom.hex(4)}"
    )

    assert_equal "You're in", notification.title
    assert_equal "dummy.notifications.welcome.title", notification.title_key
    assert_equal({}, notification.params)
  end
end
