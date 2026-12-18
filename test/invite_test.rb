# frozen_string_literal: true

require "test_helper"

class InviteTest < Minitest::Test
  User = Struct.new(:invited_at, :confirmed, :otp) do
    def confirmed?
      confirmed
    end

    def registered_with_otp?
      otp
    end
  end

  def test_unconfirmed_is_an_invited_otp_user_who_has_not_confirmed
    invited = User.new(Time.current, false, true)

    assert RecordingStudioUser::Invite.unconfirmed?(invited)
    refute RecordingStudioUser::Invite.unconfirmed?(nil)
    refute RecordingStudioUser::Invite.unconfirmed?(User.new(nil, false, true))
    refute RecordingStudioUser::Invite.unconfirmed?(User.new(Time.current, true, true))
    refute RecordingStudioUser::Invite.unconfirmed?(User.new(Time.current, false, false))
  end
end
