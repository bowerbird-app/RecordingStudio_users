# frozen_string_literal: true

module RecordingStudioUser
  module Services
    # Writes the verified address onto the user. A lost race becomes Taken
    # instead of an unhandled unique-index error.
    class CommitEmailChange
      class Taken < StandardError; end

      def self.call(user:, email:)
        new(user: user, email: email).call
      end

      def initialize(user:, email:)
        @user = user
        @email = EmailAddress.normalize(email)
      end

      def call
        @user.with_lock { write! }
        @email
      rescue ActiveRecord::RecordNotUnique
        raise Taken
      rescue ActiveRecord::RecordInvalid => e
        raise Taken if email_taken?(e)

        raise
      end

      private

      def write!
        raise Taken if EmailAddress.taken?(@user, @email)

        @user.skip_reconfirmation! if @user.respond_to?(:skip_reconfirmation!)
        @user.email = @email
        @user.save!
      end

      def email_taken?(error)
        error.record.errors.of_kind?(:email, :taken)
      end
    end
  end
end
