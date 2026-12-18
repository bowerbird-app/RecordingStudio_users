# frozen_string_literal: true

module RecordingStudioUser
  module Services
    # Confirms an invited OTP user after the sign-in code checks out.
    # Profile fields come from the pending hash, or from the email local part.
    class CompleteInvite
      def self.call(...)
        new(...).call
      end

      def initialize(user:, challenge:, session: nil)
        @user = user
        @challenge = challenge
        @session = session
      end

      def call
        validate!
        return @user if completed?

        confirm_and_provision!
        instrument_completion!
        @user
      rescue StandardError
        roll_back_confirmation!
        raise
      end

      private

      def validate!
        raise ArgumentError, "invite completion requires an invited user" unless Invite.unconfirmed?(@user)
        raise ArgumentError, "challenge purpose must be registration" unless @challenge.registration?
      end

      def completed?
        @user.reload
        @user.confirmed? && RecordingStudioUser.profile_for(@user).present?
      end

      def confirm_and_provision!
        ActiveRecord::Base.transaction do
          persist_confirmation!
          provision_profile!
        end
        @user.reload
      end

      def persist_confirmation!
        return if @user.reload.confirmed?

        raise ArgumentError, "invite completion requires Devise confirmable" unless @user.respond_to?(:confirm)

        @user.confirm
        @user.reload
        return if @user.confirmed?

        raise ActiveRecord::RecordNotSaved, "invite could not confirm user"
      end

      def provision_profile!
        if PendingProfile.read(@user).present?
          PendingProfile.apply!(@user)
        else
          RecordingStudioUser.record_profile!(@user, actor: @user, **Profile.default_attributes_for(@user))
        end
        ProfileOwner.ensure_profile_owner!(@user)
      end

      def instrument_completion!
        ActiveSupport::Notifications.instrument(
          "otp.registration_completed.recording_studio_user",
          user_id: @user.id,
          challenge_id: @challenge.id
        )
        source = SignupSource.read(@session)
        RegistrationCompleted.emit!(user_id: @user.id, method: :otp, source: source)
        SignupSource.clear!(@session)
      end

      def roll_back_confirmation!
        @user.reload
        return unless @user.confirmed? && RecordingStudioUser.profile_for(@user).nil?

        @user.update_column(:confirmed_at, nil)
      end
    end
  end
end
