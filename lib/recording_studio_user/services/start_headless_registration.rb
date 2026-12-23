# frozen_string_literal: true

module RecordingStudioUser
  module Services
    class StartHeadlessRegistration < RecordingStudio::Services::BaseService
      def initialize(email:, request:)
        super()
        @email = email
        @request = request
      end

      private

      def perform
        email = AuthEmailPrefill.safe_email(@email)&.downcase
        return failure(:invalid_email) if email.blank?
        return suppress_invited(email) if invited_pending?(email)

        issue_or_suppress(email)
      end

      def issue_or_suppress(email)
        result = RequestOtp.call(email: email, purpose: :registration, request: @request, session: nil)
        return success(status: :throttled) if result.throttled?
        return success(verification_payload(SecureRandom.uuid)) unless result.issued?

        success(verification_payload(result.challenge_id))
      end

      def invited_pending?(email)
        user_class = RecordingStudioUser.config.user_class
        user = user_class.find_by(email: email) || user_class.where("LOWER(email) = ?", email).first
        Invite.unconfirmed?(user)
      end

      def suppress_invited(email)
        return success(status: :throttled) unless reserve_rate_limit?(email)

        success(verification_payload(SecureRandom.uuid))
      end

      def reserve_rate_limit?(email)
        keys = [
          OtpRateLimiter.limit_key(:email, OtpRateLimiter.email_key(email)),
          OtpRateLimiter.limit_key(:ip, @request&.remote_ip)
        ].compact
        OtpRateLimiter.allow_requests!(scope: :issue, keys: keys)
        true
      rescue OtpRateLimiter::RateLimited
        false
      end

      def verification_payload(challenge_id)
        {
          status: "verification_required",
          challenge_id: challenge_id,
          expires_in: RecordingStudioUser.config.otp_expires_in.to_i
        }
      end
    end
  end
end
