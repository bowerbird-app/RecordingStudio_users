# frozen_string_literal: true

module RecordingStudioUser
  module Services
    # Creates or refreshes an unconfirmed user and sends the sign-in invite.
    # A confirmed address is left untouched and no mail is sent.
    class InviteUser
      Result = Struct.new(:user, :error, keyword_init: true) do
        def ok?
          error.nil?
        end
      end

      def self.call(...)
        new(...).call
      end

      def initialize(email:, first_name: nil, last_name: nil)
        @email = email
        @first_name = first_name
        @last_name = last_name
      end

      def call
        raise ArgumentError, "OTP sign-in is not enabled" unless Invite.otp_sign_in_enabled?

        email = OtpRateLimiter.normalize_email(@email)
        return Result.new(error: :invalid_email) unless AuthEmailPrefill.safe_email(email)

        user = find_user(email)
        return Result.new(error: :already_confirmed) if user&.confirmed?

        user = user ? refresh!(user) : create!(email)
        return Result.new(error: :already_confirmed) if user.confirmed?

        deliver!(user)
        Result.new(user: user)
      end

      private

      def find_user(email)
        user_class = RecordingStudioUser.config.user_class
        user_class.find_by(email: email) ||
          user_class.where("LOWER(email) = ?", email).first
      end

      def create!(email)
        user = RecordingStudioUser.create_unconfirmed_user!(email: email)
        return user if user.confirmed?

        stamp!(user)
        store_profile!(user)
        user
      end

      def refresh!(user)
        stamp!(user)
        store_profile!(user) if names_given?
        user
      end

      def stamp!(user)
        user.update!(invited_at: Time.current)
      end

      def names_given?
        profile_names.values.any?(&:present?)
      end

      def profile_names
        {
          first_name: @first_name.to_s.strip.presence,
          last_name: @last_name.to_s.strip.presence
        }
      end

      def store_profile!(user)
        PendingProfile.store!(user, profile_names)
      end

      def deliver!(user)
        AuthMailer.deliver(AuthMailer.invite(user.id))
      end
    end
  end
end
