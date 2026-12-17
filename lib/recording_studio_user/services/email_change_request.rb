# frozen_string_literal: true

module RecordingStudioUser
  module Services
    # Checks the current password, then the new address, before a code is sent.
    class EmailChangeRequest
      Result = Struct.new(:status, :email, :error, keyword_init: true) do
        def accepted?
          status == :accepted
        end

        def rejected?
          status == :rejected
        end

        def invalid?
          status == :invalid
        end

        def self.accepted(email)
          new(status: :accepted, email: email)
        end

        def self.rejected
          new(status: :rejected)
        end

        def self.invalid(error)
          new(status: :invalid, error: error)
        end
      end

      def self.call(user:, email:, password:)
        new(user: user, email: email, password: password).call
      end

      def initialize(user:, email:, password:)
        @user = user
        @email = email
        @password = password
      end

      def call
        return Result.rejected unless password_ok?

        problem = email_problem
        return Result.invalid(problem) if problem

        Result.accepted(normalized_email)
      end

      private

      def password_ok?
        ConfirmCurrentPassword.call(user: @user, password: @password)
      end

      def email_problem
        return :blank if normalized_email.blank?
        return :invalid unless EmailAddress.valid_format?(normalized_email)
        return :unchanged if normalized_email == EmailAddress.normalize(@user.email)
        return :taken if EmailAddress.taken?(@user, normalized_email)

        nil
      end

      def normalized_email
        @normalized_email ||= EmailAddress.normalize(@email)
      end
    end
  end
end
