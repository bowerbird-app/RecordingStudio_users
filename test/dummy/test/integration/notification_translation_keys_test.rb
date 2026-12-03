# frozen_string_literal: true

require "test_helper"

class NotificationTranslationKeysTest < ActiveSupport::TestCase
  LABEL_KEYS = {
    registration_otp: "recording_studio_user.otp.registration_label",
    login_otp: "recording_studio_user.otp.login_label",
    sign_in_lockout: "recording_studio_user.otp.sign_in_lockout_label",
    sign_in_link: "recording_studio_user.otp.sign_in_link_label"
  }.freeze

  setup do
    @user = User.find_or_initialize_by(email: "notification-keys@example.com")
    @user.password = "Password123!"
    @user.password_confirmation = "Password123!"
    @user.registered_with = "password"
    @user.skip_confirmation! if @user.respond_to?(:skip_confirmation!) && !@user.confirmed?
    @user.save!
  end

  test "otp notification types register label keys and translate them when read" do
    reregister!

    LABEL_KEYS.each do |key, label_key|
      type = RecordingStudioNotifications.notification_types.fetch(key)
      assert_equal label_key, type.label_key
      assert_equal I18n.t(label_key), type.localized_label
    end

    assert RecordingStudioNotifications.delivery_payload_resolvers.registered?(:registration_otp)
    assert RecordingStudioNotifications.delivery_payload_resolvers.registered?(:login_otp)
    assert RecordingStudioNotifications.delivery_payload_resolvers.registered?(:sign_in_link)
    refute RecordingStudioNotifications.delivery_payload_resolvers.registered?(:sign_in_lockout)

    I18n.backend.store_translations(:en, recording_studio_user: { otp: { login_label: "Fresh login label" } })

    type = RecordingStudioNotifications.notification_types.fetch(:login_otp)
    assert_equal "recording_studio_user.otp.login_label", type.label_key
    assert_equal "Fresh login label", type.localized_label
  ensure
    I18n.reload!
    reregister!
  end

  test "registering a notification type with a label is rejected" do
    assert_raises(ArgumentError) do
      RecordingStudioNotifications.register_notification_type(
        :frozen_label,
        label: "Frozen label",
        label_key: "recording_studio_user.otp.login_label"
      )
    end

    assert_nothing_raised do
      RecordingStudioUser::OtpNotifications.register_type!(
        :login_otp,
        label_key: "recording_studio_user.otp.login_label",
        default_channels: %i[email push],
        available_channels: %i[email push]
      )
    end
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

  private

  def reregister!
    RecordingStudioUser::OtpNotifications.instance_variable_set(:@registered, false)
    RecordingStudioUser::OtpNotifications.register!
  end
end
