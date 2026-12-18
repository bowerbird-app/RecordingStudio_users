# frozen_string_literal: true

require "test_helper"

class ProfilePhoneTest < ActiveSupport::TestCase
  setup do
    @user = RecordingStudioUser.create_user!(
      email: "phone-model-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Phone",
      last_name: "Owner",
      time_zone: "UTC",
      confirm: true
    )
  end

  test "record_profile! normalizes a number and keeps it when later keys omit it" do
    RecordingStudioUser.record_profile!(
      @user,
      first_name: "Phone",
      last_name: "Owner",
      time_zone: "UTC",
      phone_country: "AU",
      phone_number: "0412 345 678",
      show_phone_number: "0"
    )

    profile = RecordingStudioUser.profile_for(@user)
    assert_equal "AU", profile.phone_country
    assert_equal "+61412345678", profile.phone_number
    assert_equal "412345678", profile.phone_number_for_input
    refute profile.show_phone_number?

    revised = RecordingStudioUser.record_profile!(
      @user,
      first_name: "Renamed",
      last_name: "Owner",
      time_zone: "UTC"
    ).recordable
    assert_equal "Renamed", revised.first_name
    assert_equal "+61412345678", revised.phone_number
    assert_equal "AU", revised.phone_country
    refute revised.show_phone_number?
  end

  test "resubmitting the national value and a pasted e164 stay the same number" do
    RecordingStudioUser.record_profile!(
      @user,
      first_name: "Phone",
      last_name: "Owner",
      time_zone: "UTC",
      phone_country: "AU",
      phone_number: "+61 412 345 678"
    )
    profile = RecordingStudioUser.profile_for(@user)
    assert_equal "+61412345678", profile.phone_number

    again = RecordingStudioUser.record_profile!(
      @user,
      first_name: "Phone",
      last_name: "Owner",
      time_zone: "UTC",
      phone_country: profile.phone_country,
      phone_number: profile.phone_number_for_input,
      show_phone_number: ["0", "1"]
    ).recordable
    assert_equal "+61412345678", again.phone_number
    assert again.show_phone_number?
    assert_equal "+61412345678", RecordingStudioUser.public_phone_for(@user)
    assert_equal "+61412345678", RecordingStudioUser.public_phone_for(again)
  end

  test "a blank number clears the country and an invalid number is rejected" do
    RecordingStudioUser.record_profile!(
      @user,
      first_name: "Phone",
      last_name: "Owner",
      time_zone: "UTC",
      phone_country: "US",
      phone_number: "(415) 555-2671",
      show_phone_number: true
    )

    cleared = RecordingStudioUser.record_profile!(
      @user,
      first_name: "Phone",
      last_name: "Owner",
      time_zone: "UTC",
      phone_country: "US",
      phone_number: "   "
    ).recordable
    assert_nil cleared.phone_number
    assert_nil cleared.phone_country
    assert cleared.show_phone_number?
    assert_nil RecordingStudioUser.public_phone_for(cleared)

    error = assert_raises(ActiveRecord::RecordInvalid) do
      RecordingStudioUser.record_profile!(
        @user,
        first_name: "Phone",
        last_name: "Owner",
        time_zone: "UTC",
        phone_country: "US",
        phone_number: "+61412345678"
      )
    end
    assert_includes error.record.errors[:phone_number], I18n.t("recording_studio_user.profile.errors.phone_number")
    assert_nil RecordingStudioUser.profile_for(@user).phone_number
  end

  test "public_phone_for is nil while the feature is disabled" do
    RecordingStudioUser.record_profile!(
      @user,
      first_name: "Phone",
      last_name: "Owner",
      time_zone: "UTC",
      phone_country: "AU",
      phone_number: "0412345678",
      show_phone_number: true
    )
    profile = RecordingStudioUser.profile_for(@user)
    previous = RecordingStudioUser.config.profile_phone_enabled
    RecordingStudioUser.config.profile_phone_enabled = false

    assert_nil RecordingStudioUser.public_phone_for(profile)
    assert_nil RecordingStudioUser.public_phone_for(@user)
  ensure
    RecordingStudioUser.config.profile_phone_enabled = previous
  end
end
