# frozen_string_literal: true

module ActionDispatch
  module Routing
    class Mapper
      # Mount Users password and OTP auth screens with Devise-compatible route names.
      #
      #   devise_for :users,
      #              skip: %i[sessions registrations passwords],
      #              controllers: {
      #                confirmations: "recording_studio_user/auth/confirmations",
      #                omniauth_callbacks: "recording_studio_user/omniauth_callbacks"
      #              }
      #   recording_studio_user_auth_for :users
      #
      # Draws `/users/sign_in`, `/users/sign_up`, their `/email` pages, password reset, and OTP routes
      # when the matching OTP flags are on. Host initializers run before routes
      # are drawn (same rule as `mount_path` / `profile_route_path`), so OTP
      # screens are absent — not error pages — when OTP is opt-in and off.
      # Password screens work with `otp_enabled` off.
      def recording_studio_user_auth_for(name = :users, path: nil, **)
        singular = name.to_s.singularize
        mount_path = path || name.to_s
        draw_recording_studio_user_auth_screens(singular, mount_path)
        draw_recording_studio_user_auth_devise_scope(singular, mount_path)
      end

      private

      def draw_recording_studio_user_auth_screens(singular, mount_path)
        scope module: "recording_studio_user/auth", path: mount_path do
          draw_recording_studio_user_registration_routes(singular)
          draw_recording_studio_user_session_routes(singular)
          draw_recording_studio_user_otp_challenge_routes
        end
      end

      def draw_recording_studio_user_registration_routes(singular)
        get "sign_up", to: "registrations#new", as: :"new_#{singular}_registration"
        get "sign_up/email", to: "registrations#email", as: :"#{singular}_registration_email"
        post "sign_up", to: "registrations#continue"
        draw_recording_studio_user_password_registration_routes(singular)
        draw_recording_studio_user_registration_otp_routes(singular)
        draw_recording_studio_user_signup_code_routes(singular)
      end

      def draw_recording_studio_user_password_registration_routes(singular)
        return unless RecordingStudioUser.config.password_registration_allowed?

        get "sign_up/password", to: "registrations#password"
        post "sign_up/password", to: "registrations#create_password", as: :"#{singular}_registration"
      end

      def draw_recording_studio_user_registration_otp_routes(_singular)
        return unless recording_studio_user_otp_registration_routes?

        get "sign_up/otp", to: "registrations#otp"
        post "sign_up/otp", to: "registrations#create_otp"
      end

      def draw_recording_studio_user_signup_code_routes(singular)
        return unless recording_studio_user_signup_code_routes?

        get "sign_up/verify", to: "registrations#verify", as: :"verify_#{singular}_registration"
        post "sign_up/verify", to: "registrations#submit_verify"
        post "sign_up/resend", to: "registrations#resend", as: :"resend_#{singular}_registration"
      end

      def recording_studio_user_signup_code_routes?
        RecordingStudioUser.config.password_registration_allowed? ||
          recording_studio_user_otp_registration_routes?
      end

      def draw_recording_studio_user_session_routes(singular)
        get "sign_in", to: "sessions#new", as: :"new_#{singular}_session"
        get "sign_in/email", to: "sessions#email", as: :"#{singular}_session_email"
        post "sign_in", to: "sessions#continue"
        draw_recording_studio_user_password_session_routes(singular)
        draw_recording_studio_user_code_sign_in_routes(singular)
        return unless recording_studio_user_otp_login_routes?

        draw_recording_studio_user_otp_session_routes(singular)
      end

      def draw_recording_studio_user_code_sign_in_routes(singular)
        get "sign_in/code", to: "sessions#code_sign_in", as: :"#{singular}_code_sign_in"
        post "sign_in/code", to: "sessions#leave_code_sign_in"
      end

      def draw_recording_studio_user_otp_session_routes(singular)
        get "sign_in/otp", to: "sessions#otp"
        post "sign_in/otp", to: "sessions#create_otp"
        get "sign_in/link", to: "sessions#sign_in_link", as: :"#{singular}_session_link"
        post "sign_in/link", to: "sessions#submit_sign_in_link"
        get "sign_in/verify", to: "sessions#verify", as: :"verify_#{singular}_session"
        post "sign_in/verify", to: "sessions#submit_verify"
        post "sign_in/resend", to: "sessions#resend", as: :"resend_#{singular}_session"
      end

      def draw_recording_studio_user_password_session_routes(singular)
        get "sign_in/password", to: "sessions#password"
        post "sign_in/password", to: "sessions#create_password", as: :"#{singular}_session"
        return unless RecordingStudioUser.config.sign_in_code_allowed?

        post "sign_in/password/code", to: "sessions#send_code", as: :"#{singular}_session_code"
      end

      def draw_recording_studio_user_otp_challenge_routes
        return unless recording_studio_user_otp_direct_routes?

        post "otp/start", to: "otp_challenges#create", as: :recording_studio_user_otp_start
        get "otp/challenge", to: "otp_challenges#show", as: :recording_studio_user_otp_challenge
        post "otp/challenge", to: "otp_challenges#submit"
        post "otp/resend", to: "otp_challenges#resend", as: :recording_studio_user_otp_resend
      end

      def recording_studio_user_otp_direct_routes?
        RecordingStudioUser.config.otp_enabled? && (
          RecordingStudioUser.config.otp_login_enabled? ||
          RecordingStudioUser.config.otp_registration_enabled?
        )
      end

      def recording_studio_user_otp_registration_routes?
        RecordingStudioUser.config.otp_enabled? && RecordingStudioUser.config.otp_registration_enabled?
      end

      def recording_studio_user_otp_login_routes?
        RecordingStudioUser.config.otp_enabled? && RecordingStudioUser.config.otp_login_enabled?
      end

      def draw_recording_studio_user_auth_devise_scope(singular, mount_path)
        passwords = "recording_studio_user/auth/passwords"
        devise_scope singular.to_sym do
          delete "#{mount_path}/sign_out", to: "devise/sessions#destroy", as: :"destroy_#{singular}_session"
          get "#{mount_path}/password/new", to: "#{passwords}#new", as: :"new_#{singular}_password"
          get "#{mount_path}/password/edit", to: "#{passwords}#edit", as: :"edit_#{singular}_password"
          post "#{mount_path}/password", to: "#{passwords}#create", as: :"#{singular}_password"
          match "#{mount_path}/password", to: "#{passwords}#update", via: %i[put patch]
        end
      end
    end
  end
end
