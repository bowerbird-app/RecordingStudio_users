# frozen_string_literal: true

require "test_helper"
require Rails.root.join("db/migrate/20261217120000_add_target_email_to_recording_studio_user_otp_challenges")

class EmailChangeSchemaTest < ActiveSupport::TestCase
  test "target_email is installed and the added migration can run twice" do
    assert_includes RecordingStudioUser::OtpChallenge.column_names, "target_email"
    assert_empty RecordingStudioUser::OtpSetup.missing_schema

    migration = AddTargetEmailToRecordingStudioUserOtpChallenges.new
    migration.verbose = false
    migration.up
    migration.up

    assert_includes RecordingStudioUser::OtpChallenge.column_names, "target_email"
  end

  test "dropping target_email is reported and rolls back" do
    connection = User.connection

    connection.transaction do
      connection.remove_column(:recording_studio_user_otp_challenges, :target_email)
      connection.schema_cache.clear!
      RecordingStudioUser::OtpChallenge.reset_column_information

      assert_includes(
        RecordingStudioUser::OtpSetup.missing_schema,
        "target_email on recording_studio_user_otp_challenges"
      )
      raise ActiveRecord::Rollback
    end
  ensure
    User.connection.schema_cache.clear!
    RecordingStudioUser::OtpChallenge.reset_column_information
    assert_includes RecordingStudioUser::OtpChallenge.column_names, "target_email"
  end
end
