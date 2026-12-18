# frozen_string_literal: true

module RecordingStudioUser
  # Session binding and the verified password write for the password screens.
  module PasswordChangeSupport
    extend ActiveSupport::Concern

    PURPOSE = "password_change"
    class Mismatch < StandardError; end

    private

    def prepare_screen
      @current_email = current_user.email
      @password_mode = current_user.encrypted_password.present? ? "change" : "set"
      @masked_email = OtpCodeForm.mask(current_user.email)
    end

    def password_rejection
      result = Services::NewPassword.call(
        password: params[:password],
        confirmation: params[:password_confirmation]
      )
      @chosen_password = result.password
      result.error
    end

    def issue_code
      render_issue(issue_password_change)
    end

    def issue_password_change
      Services::IssueOtp.call(
        user: current_user,
        purpose: PURPOSE,
        request: request,
        session: session
      )
    end

    def verify_submitted_code
      RecordingStudioUser.verify_otp!(
        challenge_id: session[:otp_challenge_id],
        code: params[:code],
        purpose: PURPOSE,
        session: session,
        after_success: method(:commit_verified_password!)
      )
    end

    def commit_verified_password!(challenge)
      raise Mismatch unless challenge.user_id == current_user.id

      write_password!
      Services::AccountLockout.reset_password!(current_user)
      PasswordChanged.publish!(user: current_user, action: @password_action)
    end

    def write_password!
      current_user.with_lock { assign_password! }
    end

    def assign_password!
      @password_action = current_user.encrypted_password.present? ? :changed : :set
      current_user.password = @chosen_password
      current_user.password_confirmation = @chosen_password
      current_user.save!
    end

    def issue_resend(_challenge)
      RecordingStudioUser.resend_otp!(
        user: current_user,
        purpose: PURPOSE,
        request: request,
        session: session
      )
    end

    def session_user_matches?
      session[:otp_user_id].to_s == current_user.id.to_s &&
        session[:otp_purpose].to_s == PURPOSE
    end

    def bound_challenge
      return unless session_user_matches?

      OtpChallenge.active.find_by(
        id: session[:otp_challenge_id],
        user_id: current_user.id,
        purpose: PURPOSE
      )
    end

    def clear_otp_session!
      session.delete(:otp_challenge_id)
      session.delete(:otp_purpose)
      session.delete(:otp_user_id)
    end

    def copy(key)
      I18n.t("recording_studio_user.profile.password_change.#{key}")
    end
  end
end
