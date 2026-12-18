# frozen_string_literal: true

module RecordingStudioUser
  # Renders and redirects for the change-email screens.
  module EmailChangeResponses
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
      redirect_to verify_email_profile_path, notice: copy("sent")
    end

    def render_password_rejected
      @password_error = copy("password")
      render :edit, status: :unprocessable_entity
    end

    def render_email_invalid(error)
      @email_error = copy("errors.#{error}")
      render :edit, status: :unprocessable_entity
    end

    def render_could_not_send
      flash.now[:alert] = copy("could_not_send")
      render :edit, status: :unprocessable_entity
    end

    def render_throttled(template)
      @masked_email = masked_target if template == :verify
      flash.now[:alert] = I18n.t("recording_studio_user.auth.give_it_a_minute")
      render template, status: :too_many_requests
    end

    def render_verify_failure(result)
      @masked_email = masked_target
      flash.now[:alert] = verify_alert(result)
      render :verify, status: :unprocessable_entity
    end

    def render_session_mismatch
      flash.now[:alert] = I18n.t("recording_studio_user.auth.verify.session_mismatch")
      render :verify, status: :unprocessable_entity
    end

    def finish_verified
      refresh_persistent_sign_in!(current_user)
      clear_otp_session!
      redirect_to profile_path, notice: copy("updated")
    end

    def email_taken!
      current_user.reload
      redirect_to edit_email_profile_path, alert: copy("errors.taken")
    end

    def start_over
      redirect_to edit_email_profile_path, alert: copy("start_over")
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
