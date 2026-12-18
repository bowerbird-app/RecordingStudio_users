# frozen_string_literal: true

require "test_helper"

class NewPasswordTest < ActiveSupport::TestCase
  setup do
    @previous = RecordingStudioUser.config.require_password_confirmation
    RecordingStudioUser.config.require_password_confirmation = false
  end

  teardown do
    RecordingStudioUser.config.require_password_confirmation = @previous
  end

  test "blank, short, and over-long passwords are refused before a code is involved" do
    assert_equal :blank, check("").error
    assert_equal :too_short, check("short").error
    assert_equal :too_long, check("a" * (Devise.password_length.max + 1)).error
    assert_nil check("NewPassword123!").error
    assert_predicate check("NewPassword123!"), :accepted?
  end

  test "a mismatch is refused only when confirmation is required" do
    assert_nil check("NewPassword123!", "nope").error

    RecordingStudioUser.config.require_password_confirmation = true

    assert_equal :confirmation, check("NewPassword123!", "nope").error
    assert_equal :confirmation, check("NewPassword123!", "").error
    assert_nil check("NewPassword123!", "NewPassword123!").error
  end

  private

  def check(password, confirmation = nil)
    RecordingStudioUser::Services::NewPassword.call(password: password, confirmation: confirmation)
  end
end
