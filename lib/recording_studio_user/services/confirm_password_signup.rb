# frozen_string_literal: true

module RecordingStudioUser
  module Services
    class ConfirmPasswordSignup < RecordingStudio::Services::BaseService
      def initialize(user:, session:)
        super()
        @user = user
        @session = session
        @already_confirmed = true
      end

      private

      def perform
        raise ArgumentError, "user is required" if @user.blank?
        raise ArgumentError, "email proof requires Devise confirmable" unless @user.respond_to?(:confirm)

        @already_confirmed = @user.confirmed?
        confirm_and_provision!
        success(user: @user.reload, already_confirmed: @already_confirmed)
      rescue StandardError
        roll_back_confirmation!
        raise
      end

      def confirm_and_provision!
        ActiveRecord::Base.transaction do
          PasswordConfirmation.bind(@session) { @user.confirm }
          raise ActiveRecord::RecordNotSaved, "password signup could not confirm user" unless @user.confirmed?

          provision_profile! unless @already_confirmed
        end
      end

      def provision_profile!
        PendingProfile.apply!(@user)
        ProfileOwner.ensure_profile_owner!(@user)
      end

      def roll_back_confirmation!
        return if @already_confirmed
        return if @user.blank? || !@user.persisted?

        @user.reload
        return unless @user.confirmed? && RecordingStudioUser.profile_for(@user).nil?

        @user.update_column(:confirmed_at, nil)
      end

      def service_args
        { user_id: @user&.id }
      end
    end
  end
end
