# frozen_string_literal: true

module RecordingStudioUser
  # Session binding for the code screen and the one-time password write.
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
      Services::IssueOtp.call(user: current_user, purpose: PURPOSE, request: request, session: session)
    end

    def verify_submitted_code
      RecordingStudioUser.verify_otp!(
        challenge_id: session[:otp_challenge_id],
        code: params[:code],
        purpose: PURPOSE,
        session: session,
        after_success: method(:claim_verified_challenge!)
      )
    end

    def claim_verified_challenge!(challenge)
      raise Mismatch unless challenge.user_id == current_user.id
    end

    def remember_password_grant!(challenge)
      PasswordChangeGrant.write(session, user_id: current_user.id, challenge_id: challenge.id)
    end

    def commit_granted_password!
      return unless redeem_grant!(granted_challenge)

      Services::AccountLockout.reset_password!(current_user)
      PasswordChanged.publish!(user: current_user, action: @password_action)
      @password_action
    end

    # verified_at is the single-use mark. OtpRateLimiter counts cache keys under
    # recording_studio_user:otp:rl, not challenge rows, so this row stays.
    def redeem_grant!(challenge)
      return unless challenge

      current_user.with_lock { redeem_locked_grant!(challenge) }
    end

    def redeem_locked_grant!(challenge)
      fresh = OtpChallenge.lock.find_by(id: challenge.id, user_id: current_user.id, purpose: PURPOSE)
      return unless redeemable?(fresh)

      assign_password!
      fresh.update!(verified_at: Time.current)
      clear_password_grant!
      fresh
    end

    def assign_password!
      @password_action = current_user.encrypted_password.present? ? :changed : :set
      current_user.password = @chosen_password
      current_user.password_confirmation = @chosen_password
      current_user.save!
    end

    def issue_resend(_challenge)
      RecordingStudioUser.resend_otp!(user: current_user, purpose: PURPOSE, request: request, session: session)
    end

    def session_user_matches?
      session[:otp_user_id].to_s == current_user.id.to_s && session[:otp_purpose].to_s == PURPOSE
    end

    def bound_challenge
      return unless session_user_matches?

      OtpChallenge.active.find_by(id: session[:otp_challenge_id], user_id: current_user.id, purpose: PURPOSE)
    end

    def granted_challenge
      grant = PasswordChangeGrant.current(session, user_id: current_user.id)
      return unless grant

      challenge = OtpChallenge.find_by(id: grant["challenge_id"], user_id: current_user.id, purpose: PURPOSE)
      challenge if redeemable?(challenge)
    end

    def redeemable?(challenge)
      challenge&.consumed? && challenge.verified_at.nil? && challenge.consumed_at >= PasswordChangeGrant::TTL.ago
    end

    def clear_otp_session!
      session.delete(:otp_challenge_id)
      session.delete(:otp_purpose)
      session.delete(:otp_user_id)
    end

    def clear_password_grant!
      PasswordChangeGrant.clear(session)
    end

    def copy(key)
      I18n.t("recording_studio_user.profile.password_change.#{key}")
    end
  end
end
