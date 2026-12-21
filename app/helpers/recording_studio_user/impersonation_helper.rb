# frozen_string_literal: true

module RecordingStudioUser
  module ImpersonationHelper
    def recording_studio_user_impersonation_banner
      return unless impersonating_user?

      render RecordingStudioUser::ImpersonationBanner.new(
        name: RecordingStudioUser.display_name_for(current_user),
        stop_path: recording_studio_user_stop_impersonating_path
      )
    end

    def recording_studio_user_stop_impersonating_path
      return recording_studio_users.impersonation_path if respond_to?(:recording_studio_users)

      "#{RecordingStudioUser.config.mount_path}/impersonation"
    end
  end
end
