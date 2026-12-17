# frozen_string_literal: true

module RecordingStudioUser
  class EmailChangesController < ApplicationController
    include EmailChangeSupport
    include EmailChangeResponses

    before_action :require_email_change_enabled!
    before_action :authenticate_user!
    before_action :set_profile
    before_action :authorize_profile_edit!
    before_action :prepare_form, only: %i[edit create]

    def edit; end

    def create
      outcome = email_change_request
      return render_password_rejected if outcome.rejected?
      return render_email_invalid(outcome.error) if outcome.invalid?

      issue_code(outcome.email)
    end

    def verify
      return start_over unless bound_challenge

      @masked_email = masked_target
    end

    def submit_verify
      return render_session_mismatch unless session_user_matches?

      result = verify_submitted_code
      return finish_verified if result.success?

      render_verify_failure(result)
    rescue Services::CommitEmailChange::Taken
      email_taken!
    rescue EmailChangeSupport::Mismatch
      render_session_mismatch
    end

    def resend
      challenge = bound_challenge
      return start_over unless challenge

      render_resend(issue_resend(challenge))
    end

    private

    def require_email_change_enabled!
      head :not_found unless RecordingStudioUser.config.email_change_enabled?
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
      @profile_recording.present? && RecordingStudioAccessible.authorized?(
        actor: current_user,
        recording: @profile_recording,
        role: :edit
      )
    end
  end
end
