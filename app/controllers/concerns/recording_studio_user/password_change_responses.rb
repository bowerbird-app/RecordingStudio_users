# frozen_string_literal: true

module RecordingStudioUser
  # Renders and redirects for the password screens.
  module PasswordChangeResponses
    extend ActiveSupport::Concern

    included do
      include RecordingStudioUser::Auth::PersistentSignIn
    end

    private

    def render_issue(result)
      return redirect_issued if result.issued?
      return render_throttled(:edit) if result.throttled?

      render_could_not_send
    end

    def render_resend(result)
      return redirect_issued if result&.issued?
      return render_throttled(:verify) if result&.throttled?

      start_over
    end

    def redirect_issued
      redirect_to verify_password_profile_path, notice: copy("sent")
    end

    def open_password_step(challenge)
      remember_password_grant!(challenge)
      clear_otp_session!
      redirect_to new_password_profile_path
    end

    def render_password_rejected(error)
      assign_password_error(error)
      render :new, status: :unprocessable_entity
    end

    def assign_password_error(error)
      message = password_error_message(error)
      if error == :confirmation
        @confirmation_error = message
      else
        @password_error = message
      end
    end

    def password_error_message(error)
      I18n.t(
        "recording_studio_user.profile.password_change.errors.#{error}",
        count: RecordingStudioUser.config.minimum_password_length
      )
    end

    def render_could_not_send
      flash.now[:alert] = copy("could_not_send")
      render :edit, status: :unprocessable_entity
    end

    def render_throttled(template)
      flash.now[:alert] = I18n.t("recording_studio_user.auth.give_it_a_minute")
      render template, status: :too_many_requests
    end

    def render_verify_failure(result)
      flash.now[:alert] = verify_alert(result)
      render :verify, status: :unprocessable_entity
    end

    def render_session_mismatch
      flash.now[:alert] = I18n.t("recording_studio_user.auth.verify.session_mismatch")
      render :verify, status: :unprocessable_entity
    end

    def finish_verified
      refresh_persistent_sign_in!(current_user)
      bypass_sign_in(current_user)
      redirect_to profile_path, notice: copy(@password_action == :set ? "set" : "changed")
    end

    def start_over
      redirect_to edit_password_profile_path, alert: copy("start_over")
    end

    def missing_password_grant
      clear_password_grant!
      start_over
    end

    def verify_alert(result)
      return I18n.t("recording_studio_user.auth.that_code_did_not_work") unless result

      I18n.t(
        "recording_studio_user.auth.verify.#{result.reason}",
        default: I18n.t("recording_studio_user.auth.that_code_did_not_work")
      )
    end
  end
end
