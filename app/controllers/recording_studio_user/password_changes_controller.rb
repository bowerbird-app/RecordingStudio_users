# frozen_string_literal: true

module RecordingStudioUser
  class PasswordChangesController < ApplicationController
    include PasswordChangeSupport
    include PasswordChangeResponses

    before_action :require_password_change_enabled!
    before_action :authenticate_user!
    before_action :set_profile
    before_action :authorize_profile_edit!
    before_action :prepare_screen
    before_action :require_password_grant!, only: %i[new update]

    def edit; end

    def create
      issue_code
    end

    def verify
      return start_over unless bound_challenge

      @masked_email = OtpCodeForm.mask(current_user.email)
    end

    def submit_verify
      return render_session_mismatch unless session_user_matches?

      result = verify_submitted_code
      return open_password_step(result.challenge) if result.success?

      render_verify_failure(result)
    rescue PasswordChangeSupport::Mismatch
      render_session_mismatch
    end

    def resend
      challenge = bound_challenge
      return start_over unless challenge

      render_resend(issue_resend(challenge))
    end

    def new; end

    def update
      rejection = password_rejection
      return render_password_rejected(rejection) if rejection
      return finish_verified if commit_granted_password!

      missing_password_grant
    end

    private

    def require_password_change_enabled!
      head :not_found unless RecordingStudioUser.config.password_change_enabled?
    end

    def set_profile
      @user = current_user
      @profile_recording = RecordingStudioUser.profile_recording_for(current_user)
      @profile = @profile_recording&.recordable
    end

    def authorize_profile_edit!
      return if profile_edit_allowed?

      head :forbidden
    end

    def profile_edit_allowed?
      @profile_recording.present? && RecordingStudioUser::ProfileAccess.authorized?(
        current_user,
        @profile_recording,
        role: :edit
      )
    end

    def require_password_grant!
      return if granted_challenge

      missing_password_grant
    end
  end
end
