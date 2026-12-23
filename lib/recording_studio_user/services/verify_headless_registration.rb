# frozen_string_literal: true

module RecordingStudioUser
  module Services
    class VerifyHeadlessRegistration < RecordingStudio::Services::BaseService
      UUID = /\A[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}\z/i

      class Ineligible < StandardError; end

      handles Ineligible

      def initialize(challenge_id:, code:)
        super()
        @challenge_id = challenge_id.to_s
        @code = code
      end

      private

      def perform
        return failure(:verification_failed) unless UUID.match?(@challenge_id)
        return failure(:verification_failed) unless presented_verify.success?

        success(status: "registered")
      end

      def presented_verify
        VerifyOtp.call(
          challenge_id: @challenge_id,
          code: @code,
          purpose: "registration",
          session: nil,
          binding: :presented,
          after_success: method(:complete!)
        )
      end

      def complete!(challenge)
        user = challenge.user
        raise Ineligible unless registrable?(user)

        CompleteRegistration.call(user: user, challenge: challenge, session: nil)
      end

      def registrable?(user)
        pending_otp_user?(user) && !Invite.unconfirmed?(user) && !locked?(user) && !disabled?(user)
      end

      def pending_otp_user?(user)
        user.present? && user.respond_to?(:registered_with_otp?) && user.registered_with_otp? && !user.confirmed?
      end

      def locked?(user)
        user.respond_to?(:access_locked?) && user.access_locked?
      end

      def disabled?(user)
        return false unless user.respond_to?(:active_for_authentication?)
        return false if user.registered_with_otp? && !user.confirmed?

        !user.active_for_authentication?
      end
    end
  end
end
