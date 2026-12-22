# frozen_string_literal: true

require "test_helper"

class RegistrationNotificationsTest < Minitest::Test
  def test_register_and_notify_are_noops_when_notifications_is_absent
    refute defined?(RecordingStudioNotifications)

    assert_nil RecordingStudioUser::RegistrationNotifications.register!
    assert_nil RecordingStudioUser::RegistrationNotifications.notify!(user_id: "missing")
  end

  def test_registration_completed_calls_the_registration_notification
    source = File.read(File.expand_path("../lib/recording_studio_user/registration_completed.rb", __dir__))

    assert_includes source, "RegistrationNotifications.notify!(user_id: user_id)"
  end
end
