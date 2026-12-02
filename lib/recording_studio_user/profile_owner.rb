# frozen_string_literal: true

module RecordingStudioUser
  # Owner grant for a Profile recording. An unconfirmed user is not eligible,
  # so the grant waits until confirmation.
  module ProfileOwner
    module_function

    def ensure_profile_owner!(user)
      recording = Directory.profile_recording_for(user)
      return if recording.nil?
      return if ProfileAccess.authorized?(user, recording, role: :admin)

      bootstrap_profile_owner!(user, recording)
    end

    def bootstrap_profile_owner!(user, recording)
      return unless RecordingStudioUser.access_eligible?(user)

      result = RecordingStudioAccessible.bootstrap_owner_access!(recording: recording, actor: user)
      raise result.error if result.failure?

      result.value
    end
  end
end
