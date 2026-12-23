# frozen_string_literal: true

module RecordingStudioUser
  # Engine route groups kept in methods so Metrics/BlockLength can apply.
  module EngineRoutes
    # Profile paths stay together so the route module stays within its length limit.
    module ProfileRoutes
      def draw_profile(mapper)
        mapper.resource :profile, only: %i[show edit update], path: RecordingStudioUser.config.profile_route_path do
          mapper.get "sign-in-methods", to: "sign_in_methods#show", as: :sign_in_methods
          mapper.resources :identities, only: %i[destroy], param: :provider
          draw_profile_email(mapper)
          draw_profile_password(mapper)
        end
      end

      def draw_profile_password(mapper)
        mapper.get "password", to: "password_changes#edit", as: :edit_password
        mapper.post "password", to: "password_changes#create", as: :password
        mapper.get "password/verify", to: "password_changes#verify", as: :verify_password
        mapper.post "password/verify", to: "password_changes#submit_verify"
        mapper.post "password/resend", to: "password_changes#resend", as: :resend_password
        mapper.get "password/new", to: "password_changes#new", as: :new_password
        mapper.match "password/new", to: "password_changes#update", via: %i[post patch]
      end

      def draw_profile_email(mapper)
        mapper.get "email", to: "email_changes#edit", as: :edit_email
        mapper.post "email", to: "email_changes#create", as: :email
        mapper.get "email/verify", to: "email_changes#verify", as: :verify_email
        mapper.post "email/verify", to: "email_changes#submit_verify"
        mapper.post "email/resend", to: "email_changes#resend", as: :resend_email
      end
    end
    extend ProfileRoutes

    module_function

    def draw(mapper)
      draw_otp_codes(mapper)
      draw_profile(mapper)
      draw_admin(mapper)
      draw_auth(mapper)
      HeadlessRoutes.draw(mapper)
    end

    def draw_otp_codes(mapper)
      return unless RecordingStudioUser.config.otp_enabled?

      mapper.resources :otp_codes, only: :show
    end

    def draw_admin(mapper)
      path = RecordingStudioUser.config.admin_route_path
      mapper.get path, to: "admin/users#index", as: :admin
      mapper.get "#{path}/invites/new", to: "admin/invites#new", as: :new_admin_invite
      mapper.post "#{path}/invites", to: "admin/invites#create", as: :admin_invites
      mapper.post "#{path}/impersonations/:user_id", to: "admin/impersonations#create", as: :admin_impersonation
      mapper.delete "impersonation", to: "admin/impersonations#destroy", as: :impersonation
    end

    def draw_auth(mapper)
      mapper.scope module: :auth, path: "auth" do
        draw_registration_auth(mapper)
        draw_session_auth(mapper)
        draw_password_auth(mapper)
        draw_direct_otp(mapper)
      end
    end

    def draw_registration_auth(mapper)
      mapper.get "sign_up", to: "registrations#new", as: :sign_up
      mapper.get "sign_up/email", to: "registrations#email", as: :sign_up_email
      mapper.post "sign_up", to: "registrations#continue"
      draw_password_registration(mapper)
      draw_registration_otp(mapper)
      draw_signup_code(mapper)
    end

    def draw_password_registration(mapper)
      return unless RecordingStudioUser.config.password_registration_allowed?

      mapper.get "sign_up/password", to: "registrations#password", as: :sign_up_password
      mapper.post "sign_up/password", to: "registrations#create_password"
    end

    def draw_registration_otp(mapper)
      return unless RecordingStudioUser.config.otp_enabled? && RecordingStudioUser.config.otp_registration_enabled?

      mapper.get "sign_up/otp", to: "registrations#otp", as: :sign_up_otp
      mapper.post "sign_up/otp", to: "registrations#create_otp"
    end

    def draw_signup_code(mapper)
      return unless signup_code_routes?

      mapper.get "sign_up/verify", to: "registrations#verify", as: :sign_up_verify
      mapper.post "sign_up/verify", to: "registrations#submit_verify"
      mapper.post "sign_up/resend", to: "registrations#resend", as: :sign_up_resend
    end

    def signup_code_routes?
      config = RecordingStudioUser.config
      config.password_registration_allowed? || (config.otp_enabled? && config.otp_registration_enabled?)
    end

    def draw_session_auth(mapper)
      mapper.get "sign_in", to: "sessions#new", as: :sign_in
      mapper.get "sign_in/email", to: "sessions#email", as: :sign_in_email
      mapper.post "sign_in", to: "sessions#continue"
      mapper.get "sign_in/password", to: "sessions#password", as: :sign_in_password
      mapper.post "sign_in/password", to: "sessions#create_password"
      mapper.get "sign_in/code", to: "sessions#code_sign_in", as: :code_sign_in
      mapper.post "sign_in/code", to: "sessions#leave_code_sign_in"
      draw_sign_in_code(mapper)
      draw_session_otp(mapper)
    end

    def draw_sign_in_code(mapper)
      return unless RecordingStudioUser.config.sign_in_code_allowed?

      mapper.post "sign_in/password/code", to: "sessions#send_code", as: :sign_in_password_code
    end

    def draw_session_otp(mapper)
      return unless RecordingStudioUser.config.otp_enabled? && RecordingStudioUser.config.otp_login_enabled?

      mapper.get "sign_in/otp", to: "sessions#otp", as: :sign_in_otp
      mapper.post "sign_in/otp", to: "sessions#create_otp"
      mapper.get "sign_in/link", to: "sessions#sign_in_link", as: :sign_in_link
      mapper.post "sign_in/link", to: "sessions#submit_sign_in_link"
      mapper.get "sign_in/verify", to: "sessions#verify", as: :sign_in_verify
      mapper.post "sign_in/verify", to: "sessions#submit_verify"
      mapper.post "sign_in/resend", to: "sessions#resend", as: :sign_in_resend
    end

    def draw_direct_otp(mapper)
      return unless direct_otp_routes?

      mapper.post "otp/start", to: "otp_challenges#create", as: :otp_direct_start
      mapper.get "otp/challenge", to: "otp_challenges#show", as: :otp_direct_challenge
      mapper.post "otp/challenge", to: "otp_challenges#submit"
      mapper.post "otp/resend", to: "otp_challenges#resend", as: :otp_direct_resend
    end

    def direct_otp_routes?
      config = RecordingStudioUser.config
      config.otp_enabled? && (config.otp_login_enabled? || config.otp_registration_enabled?)
    end

    def draw_password_auth(mapper)
      mapper.get "password/new", to: "passwords#new", as: :new_password
      mapper.get "password/edit", to: "passwords#edit", as: :edit_password
      mapper.post "password", to: "passwords#create", as: :password
      mapper.match "password", to: "passwords#update", via: %i[put patch]
    end
  end

  module HeadlessRoutes
    module_function

    def draw(mapper)
      return unless RecordingStudioUser.config.headless_registration_enabled?

      mapper.scope path: "headless", module: :headless, defaults: { format: :json } do
        mapper.post "registrations", to: "registrations#create"
        mapper.post "registrations/verify", to: "registrations#verify"
      end
    end
  end
end
