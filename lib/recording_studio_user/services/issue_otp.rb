# frozen_string_literal: true

require_relative "issue_otp/result"

module RecordingStudioUser
  module Services
    class IssueOtp
      def self.call(...)
        new(...).call
      end

      # +checked_keys+ are email, IP, and session buckets that the caller
      # already reserved. When they are passed, this service does not reserve
      # them again.
      def initialize(user:, purpose:, request: nil, session: nil, rate_limit_scope: :issue,
                     checked_keys: nil, target_email: nil)
        @user = user
        @purpose = purpose.to_s
        @request = request
        @session = session
        @rate_limit_scope = rate_limit_scope.to_sym
        @checked_keys = checked_keys
        @target_email = target_email
      end

      def call
        OtpSetup.validate_schema!
        raise ArgumentError, "unknown purpose" unless OtpChallenge::PURPOSES.include?(@purpose)
        return Result.suppressed unless user_can_receive_code?
        return Result.throttled unless reserve_rate_limit!
        return Result.suppressed if deliver_lock_replacement

        challenge = issue_challenge!
        store_session!(challenge)
        deliver!(challenge)
        instrument!(:issued, challenge)
        Result.issued(challenge)
      end

      private

      def user_can_receive_code?
        return false if @user.blank?
        return PasswordConfirmation.pending?(@user) if @purpose == "confirmation"
        return !@user.confirmed? if @purpose == "registration"
        return email_change_ready? if @purpose == "email_change"

        @user.confirmed? && @user.active_for_authentication?
      end

      def reserve_rate_limit!
        return true if @checked_keys

        OtpRateLimiter.allow_requests!(scope: @rate_limit_scope, keys: limiter_keys)
        true
      rescue OtpRateLimiter::RateLimited
        false
      end

      def deliver_lock_replacement
        return unless AccountLockout.locked?(@user, :otp)

        SignInLink.deliver!(@user) if @purpose == "login"
        :replaced
      end

      def limiter_keys
        [
          OtpRateLimiter.limit_key(:email, OtpRateLimiter.email_key(normalized_email)),
          OtpRateLimiter.limit_key(:ip, @request&.remote_ip),
          OtpRateLimiter.limit_key(:session, session_id)
        ].compact
      end

      def session_id
        return if @session.blank? || @session.is_a?(Hash) || !@session.respond_to?(:id)

        @session.id
      end

      def issue_challenge!
        ActiveRecord::Base.transaction do
          revoke_existing!
          OtpChallenge.issue_for!(user: @user, purpose: @purpose, target_email: stored_target_email)
        end
      end

      def revoke_existing!
        OtpChallenge.where(user: @user, purpose: @purpose, consumed_at: nil, revoked_at: nil).lock.find_each(&:revoke!)
      end

      def store_session!(challenge)
        return unless @session

        @session[:otp_challenge_id] = challenge.id
        @session[:otp_purpose] = @purpose
        @session[:otp_user_id] = @user.id
      end

      def normalized_email
        OtpRateLimiter.normalize_email(rate_limit_address)
      end

      def instrument!(event, challenge)
        ActiveSupport::Notifications.instrument(
          "otp.#{event}.recording_studio_user",
          challenge_id: challenge.id,
          user_id: @user.id,
          purpose: @purpose
        )
      end

      def deliver!(challenge)
        action = mail_action
        challenge_id = challenge.id
        OtpDeliveryDeferral.schedule do
          AuthMailer.deliver(AuthMailer.public_send(action, challenge_id))
          instrument!(:delivered, challenge)
        end
      end

      module EmailChange
        def email_change_ready?
          normalized_target_email.present? && @user.confirmed? && @user.active_for_authentication?
        end

        def stored_target_email
          return unless @purpose == "email_change"

          normalized_target_email
        end

        def normalized_target_email
          OtpRateLimiter.normalize_email(@target_email)
        end

        def rate_limit_address
          return normalized_target_email if @purpose == "email_change"

          @user.email
        end

        def mail_action
          return :login_otp if @purpose == "login"
          return :email_change_otp if @purpose == "email_change"
          return :password_change_otp if @purpose == "password_change"

          :registration_otp
        end
      end
      include EmailChange
    end
  end
end
