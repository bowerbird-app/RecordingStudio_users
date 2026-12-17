class AddTargetEmailToRecordingStudioUserOtpChallenges < ActiveRecord::Migration[8.1]
  def up
    return if column_exists?(:recording_studio_user_otp_challenges, :target_email)

    add_column :recording_studio_user_otp_challenges, :target_email, :string
  end

  def down
    remove_column :recording_studio_user_otp_challenges, :target_email, if_exists: true
  end
end
