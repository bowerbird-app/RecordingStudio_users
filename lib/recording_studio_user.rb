# frozen_string_literal: true

require "recording_studio_user/version"
require "recording_studio_user/route_path"
require "recording_studio_user/return_to"
require "recording_studio_user/code_sign_in_token"
require "recording_studio_user/configuration"
require "recording_studio_user/rails/routes"
require "recording_studio_user/access_eligibility"
require "recording_studio_user/engine_boot"
require "recording_studio_user/engine_routes"
require "recording_studio_user/engine"
require "recording_studio_user/admin"
require "recording_studio_user/api"
require "recording_studio_user/mcp_copy"
require "recording_studio_user/metrics"
require "recording_studio_user/pending_profile"
require "recording_studio_user/auth_email_prefill"
require "recording_studio_user/invite"
require "recording_studio_user/invite_mail"
require "recording_studio_user/profile_memo"
require "recording_studio_user/phone"
require "recording_studio_user/directory"
require "recording_studio_user/profile_locales"
require "recording_studio_user/profile_attributes"
require "recording_studio_user/profile_image"
require "recording_studio_user/profile_images"
require "recording_studio_user/profile_access"
require "recording_studio_user/otp_setup"
require "recording_studio_user/otp_notifications"
require "recording_studio_user/otp_delivery_deferral"
require "recording_studio_user/services/otp_rate_limiter"
require "recording_studio_user/services/auth_rate_limiter"
require "recording_studio_user/services/issue_otp"
require "recording_studio_user/services/request_otp"
require "recording_studio_user/services/start_otp_challenge"
require "recording_studio_user/services/account_lockout"
require "recording_studio_user/services/verify_otp"
require "recording_studio_user/services/email_address"
require "recording_studio_user/services/confirm_current_password"
require "recording_studio_user/services/email_change_request"
require "recording_studio_user/services/commit_email_change"
require "recording_studio_user/email_changed"
require "recording_studio_user/services/new_password"
require "recording_studio_user/password_changed"
require "recording_studio_user/password_change_grant"
require "recording_studio_user/password_confirmation"
require "recording_studio_user/remember_sign_in"
require "recording_studio_user/services/complete_registration"
require "recording_studio_user/services/complete_invite"
require "recording_studio_user/services/invite_user"
require "recording_studio_user/services/complete_email_proof"
require "recording_studio_user/services/confirm_password_signup"
require "recording_studio_user/services/open_code_sign_in"
require "recording_studio_user/after_registration"
require "recording_studio_user/signup_source"
require "recording_studio_user/registration_completed"
require "recording_studio_user/omniauth"

locale_files = Dir[File.expand_path("../config/locales/**/*.{yml,rb}", __dir__)]
I18n.load_path |= locale_files

module RecordingStudioUser
  extend ProfileImages

  RateLimited = Services::OtpRateLimiter::RateLimited
  OtpProof = Struct.new(:purpose, keyword_init: true)

  class << self
    def config
      @config ||= Configuration.new
    end
    alias configuration config

    def configure
      yield(config) if block_given?
    end

    def display_name_for(user)
      named_value(user) || composed_name(user) || email_or_fallback(user)
    end

    def mounted_admin_path(context = nil)
      routes = context&.routes
      if routes.respond_to?(:recording_studio_users)
        routes.recording_studio_users.admin_path
      else
        "#{config.mount_path}/#{config.admin_route_path}"
      end
    end

    def people_recordable
      Directory.people_recordable
    end

    def people_root
      Directory.people_root
    end

    def profile_for(user)
      Directory.profile_for(user)
    end

    # The number other people may see. Nil unless phone numbers are enabled
    # and this profile shows the number.
    def public_phone_for(record)
      return unless config.profile_phone_enabled?

      profile = if record.respond_to?(:phone_number) && record.respond_to?(:show_phone_number?)
                  record
                else
                  profile_for(record)
                end
      return unless profile&.show_phone_number?

      profile.phone_number.presence
    end

    def access_eligible?(actor) = AccessEligibility.eligible?(actor)

    def profile_recording_for(user)
      Directory.profile_recording_for(user)
    end

    def create_user!(...)
      Directory.create_user!(...)
    end

    def record_profile!(...)
      Directory.record_profile!(...)
    end

    def create_unconfirmed_user!(email:) = Directory.create_unconfirmed_user!(email: email)

    def request_otp!(email:, purpose:, request:, session:)
      Services::RequestOtp.call(email: email, purpose: purpose, request: request, session: session)
    end

    def start_otp_challenge!(...) = Services::StartOtpChallenge.call(...)

    def remember_signup_source!(request:, source:) = SignupSource.remember_request!(request, source)

    def verify_otp!(...)
      Services::VerifyOtp.call(...)
    end

    def resend_otp!(user:, purpose:, request: nil, session: nil, target_email: nil)
      Services::IssueOtp.call(
        user: user,
        purpose: purpose,
        request: request,
        session: session,
        rate_limit_scope: :resend,
        target_email: target_email
      )
    end

    def otp_proof(challenge_id)
      challenge = OtpChallenge.find_by(id: challenge_id)
      return if challenge.blank? || challenge.consumed? || challenge.revoked?

      OtpProof.new(purpose: challenge.purpose)
    end

    def otp_message(challenge_id)
      AuthMailer.message_for(challenge_id)
    end

    def complete_registration!(...)
      Services::CompleteRegistration.call(...)
    end

    def complete_invite!(...) = Services::CompleteInvite.call(...)

    def invite_user!(...) = Services::InviteUser.call(...)

    def complete_email_proof!(...)
      Services::CompleteEmailProof.call(...)
    end

    def auth_url_for(...) = ReturnTo.auth_path(...)

    private

    def named_value(user)
      if user.respond_to?(:display_name) && user.method(:display_name).owner.name != "RecordingStudioUser::ProfiledUser"
        user.display_name.presence
      else
        %i[full_name name].filter_map do |method_name|
          user.public_send(method_name) if user.respond_to?(method_name)
        end.find(&:present?)
      end
    end

    def composed_name(user)
      profile = profile_for(user)
      return unless profile

      [profile.first_name, profile.last_name].compact_blank.join(" ").presence
    end

    def email_or_fallback(user)
      return user.email if user.respond_to?(:email) && user.email.present?

      I18n.t("recording_studio_user.profile.unnamed_user")
    end
  end
end
