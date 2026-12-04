# frozen_string_literal: true

require "test_helper"

class OtpDeliveryDeferralTest < ActiveSupport::TestCase
  setup do
    RecordingStudioUser::OtpDeliveryDeferral.discard!
  end

  teardown do
    RecordingStudioUser::OtpDeliveryDeferral.discard!
  end

  test "a held send waits for flush" do
    sent = []

    result = RecordingStudioUser::OtpDeliveryDeferral.defer do
      RecordingStudioUser::OtpDeliveryDeferral.schedule { sent << :held }
      assert RecordingStudioUser::OtpDeliveryDeferral.holding?
      assert_empty sent
      true
    end

    assert result
    refute RecordingStudioUser::OtpDeliveryDeferral.holding?
    assert_empty sent
    RecordingStudioUser::OtpDeliveryDeferral.flush!
    assert_equal [:held], sent
  end

  test "a false result and discard drop the send" do
    sent = []
    result = RecordingStudioUser::OtpDeliveryDeferral.defer do
      RecordingStudioUser::OtpDeliveryDeferral.schedule { sent << :held }
      false
    end
    refute result
    RecordingStudioUser::OtpDeliveryDeferral.flush!
    assert_empty sent

    RecordingStudioUser::OtpDeliveryDeferral.defer do
      RecordingStudioUser::OtpDeliveryDeferral.schedule { sent << :held }
      true
    end
    RecordingStudioUser::OtpDeliveryDeferral.discard!
    RecordingStudioUser::OtpDeliveryDeferral.flush!
    assert_empty sent
  end

  test "a raise before the result is stored never sends" do
    sent = []

    assert_raises(RuntimeError) do
      RecordingStudioUser::OtpDeliveryDeferral.defer do
        RecordingStudioUser::OtpDeliveryDeferral.schedule { sent << :held }
        raise "stop"
      end
    end

    refute RecordingStudioUser::OtpDeliveryDeferral.holding?
    RecordingStudioUser::OtpDeliveryDeferral.flush!
    assert_empty sent
  end

  test "schedule runs immediately when nothing is holding" do
    sent = []
    RecordingStudioUser::OtpDeliveryDeferral.schedule { sent << :now }
    assert_equal [:now], sent
  end
end
