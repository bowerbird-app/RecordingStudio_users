# frozen_string_literal: true

module RecordingStudioUser
  # Session binding and the verified email write for the change-email screens.
  module EmailChangeSupport
    extend ActiveSupport::Concern

    class Mismatch < StandardError; end

    private

    def prepare_form
      @current_email = current_user.email
      @password_required = Services::ConfirmCurrentPassword.required?(current_user)
      @email_value = params[:email].to_s
    end

    def email_change_request
      Services::EmailChangeRequest.call(
        user: current_user,
        email: params[:email],
        password: params[:current_password]
      )
    end

    def issue_code(email)
      render_issue(issue_email_change(email))
    end

    def issue_email_change(email)
      Services::IssueOtp.call(
        user: current_user,
        purpose: "email_change",
        target_email: email,
        request: request,
        session: session
      )
    end

    def verify_submitted_code
      RecordingStudioUser.verify_otp!(
        challenge_id: session[:otp_challenge_id],
        code: params[:code],
        purpose: "email_change",
        session: session,
        after_success: method(:commit_verified_email!)
      )
    end

    def commit_verified_email!(challenge)
      raise Mismatch unless challenge.user_id == current_user.id

      previous_email = current_user.email.to_s.dup
      Services::CommitEmailChange.call(user: current_user, email: challenge.target_email)
      EmailChanged.publish!(user: current_user, previous_email: previous_email)
    end

    def issue_resend(challenge)
      RecordingStudioUser.resend_otp!(
        user: current_user,
        purpose: "email_change",
        request: request,
        session: session,
        target_email: challenge.target_email
      )
    end

    def session_user_matches?
      session[:otp_user_id].to_s == current_user.id.to_s &&
        session[:otp_purpose].to_s == "email_change"
    end

    def bound_challenge
      return unless session_user_matches?

      OtpChallenge.active.find_by(
        id: session[:otp_challenge_id],
        user_id: current_user.id,
        purpose: "email_change"
      )
    end

    def masked_target
      OtpCodeForm.mask(bound_challenge&.target_email)
    end

    def clear_otp_session!
      session.delete(:otp_challenge_id)
      session.delete(:otp_purpose)
      session.delete(:otp_user_id)
    end

    def copy(key)
      I18n.t("recording_studio_user.profile.email_change.#{key}")
    end
  end
end
