# frozen_string_literal: true

module RecordingStudioUser
  module Services
    # Checks a chosen password before a one-time code is spent.
    class NewPassword
      Result = Struct.new(:accepted, :error, :password, keyword_init: true) do
        def accepted?
          accepted
        end
      end

      def self.call(password:, confirmation: nil)
        new(password:, confirmation:).call
      end

      def initialize(password:, confirmation:)
        @password = password.to_s
        @confirmation = confirmation.to_s
      end

      def call
        reason = rejection
        return Result.new(accepted: false, error: reason) if reason

        Result.new(accepted: true, error: nil, password: @password)
      end

      private

      def rejection
        return :blank if @password.blank?
        return :too_short if @password.length < minimum
        return :too_long if maximum && @password.length > maximum
        return :confirmation if confirmation_rejected?

        nil
      end

      def confirmation_rejected?
        return false unless RecordingStudioUser.config.require_password_confirmation?

        @confirmation != @password
      end

      def minimum
        RecordingStudioUser.config.minimum_password_length
      end

      def maximum
        Devise.password_length.max
      end
    end
  end
end
