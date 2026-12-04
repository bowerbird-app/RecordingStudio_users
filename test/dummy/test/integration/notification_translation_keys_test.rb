# frozen_string_literal: true

require "test_helper"

class NotificationTranslationKeysTest < ActiveSupport::TestCase
  setup do
    @user = User.find_or_initialize_by(email: "notification-keys@example.com")
    @user.password = "Password123!"
    @user.password_confirmation = "Password123!"
    @user.registered_with = "password"
    @user.skip_confirmation! if @user.respond_to?(:skip_confirmation!) && !@user.confirmed?
    @user.save!
  end

  test "lockout is the only users notification type" do
    type = RecordingStudioNotifications.notification_types.fetch(:sign_in_lockout)
    label_key = "recording_studio_user.otp.sign_in_lockout_label"

    assert_equal label_key, type.label_key
    assert_equal I18n.t(label_key), type.localized_label
    %i[registration_otp login_otp sign_in_link].each do |key|
      assert_raises(KeyError) { RecordingStudioNotifications.notification_types.fetch(key) }
      refute RecordingStudioNotifications.delivery_payload_resolvers.registered?(key)
    end
    refute RecordingStudioNotifications.delivery_payload_resolvers.registered?(:sign_in_lockout)
  end

  test "a missing title key renders the notification fallback" do
    notification = RecordingStudioNotifications.notify(
      notification_type: :generic,
      recipient: @user,
      title_key: "dummy.notifications.missing.title",
      body_key: nil,
      channels: [:in_app],
      idempotency_key: "missing-title-#{SecureRandom.hex(4)}"
    )

    assert_equal RecordingStudioNotifications::Translation.fallback_text, notification.title
    assert_equal "Notification", notification.title
  end
end
