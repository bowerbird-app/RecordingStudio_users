# frozen_string_literal: true

require "recording_studio_user/engine_boot"
require_relative "mcp_copy"

module RecordingStudioUser
  class Engine < ::Rails::Engine
    isolate_namespace RecordingStudioUser

    config.before_initialize do
      RecordingStudioUser.config.validate!
    end

    initializer "recording_studio_user.helpers", after: :set_autoload_paths do
      RecordingStudioUser::EngineBoot.load_view_helpers!
      ActiveSupport.on_load(:action_controller) do
        helper RecordingStudioUser::OmniauthHelper if respond_to?(:helper)
        helper RecordingStudioUser::AuthRoutesHelper if respond_to?(:helper)
        helper RecordingStudioUser::AuthSiteLogoHelper if respond_to?(:helper)
        helper RecordingStudioUser::ImpersonationHelper if respond_to?(:helper)
      end
      ActiveSupport.on_load(:action_view) do
        include RecordingStudioUser::OmniauthHelper
        include RecordingStudioUser::AuthRoutesHelper
        include RecordingStudioUser::AuthSiteLogoHelper
        include RecordingStudioUser::ImpersonationHelper
      end
    end

    initializer "recording_studio_user.omniauth", after: :load_config_initializers do
      RecordingStudioUser::Omniauth.register_providers!
    end

    # After host initializers, so a host access_actor_eligible assignment wins.
    # A later config.after_initialize assignment replaces this one.
    initializer "recording_studio_user.access_actor_eligible", after: :load_config_initializers do
      RecordingStudioUser::AccessEligibility.install!
    end

    initializer "recording_studio_user.profile_memo", after: :load_config_initializers do
      RecordingStudioUser::ProfileMemo.install!
    end

    config.after_initialize do
      require "omniauth/rails_csrf_protection"
      OmniAuth.config.request_validation_phase = OmniAuth::RailsCsrfProtection::TokenVerifier.new
      RecordingStudioUser::Engine.remember_omniauth_return_to!
      RecordingStudioUser::Services::OtpRateLimiter.require_shared_store!
      RecordingStudioUser::Services::AuthRateLimiter.require_shared_store!
    end

    rake_tasks do
      load RecordingStudioUser::Engine.root.join("lib/tasks/recording_studio_user_identities.rake")
    end

    # Include ProfiledUser and :omniauthable before routes draw so devise_for
    # emits OmniAuth callback routes when providers are configured.
    initializer "recording_studio_user.profiled_user", before: :set_routes_reloader_hook do
      RecordingStudioUser::EngineBoot.apply_profiled_user!
    end

    initializer "recording_studio_user.profiled_user_reload" do
      config.to_prepare { RecordingStudioUser::EngineBoot.apply_profiled_user! }
    end

    initializer "recording_studio_user.admin_definitions" do
      config.to_prepare do
        RecordingStudioUser::Admin.register!
        RecordingStudioUser::Impersonation.install!
      end
    end

    initializer "recording_studio_user.registration_notifications" do
      config.to_prepare { RecordingStudioUser::RegistrationNotifications.register! }
    end

    initializer "recording_studio_user.api" do
      config.to_prepare { RecordingStudioUser::Api.register! }
    end

    initializer "recording_studio_user.mcp", after: "recording_studio_user.api" do
      config.to_prepare { RecordingStudioUser::McpCopy.register! }
    end

    initializer "recording_studio_user.metrics" do
      config.to_prepare { RecordingStudioUser::Metrics.register! }
    end

    initializer "recording_studio_user.filter_parameters" do |app|
      app.config.filter_parameters += %i[
        otp code login_code sign_in_token code_sign_in_token remember_token
        phone_number challenge_id
      ]
    end

    def self.load_view_helpers! = EngineBoot.load_view_helpers!
    def self.apply_profiled_user! = EngineBoot.apply_profiled_user!
    def self.apply_otp_setup!(user_class) = EngineBoot.apply_otp_setup!(user_class)
    def self.load_user_class = EngineBoot.load_user_class

    def self.remember_omniauth_return_to!
      previous = OmniAuth.config.before_request_phase
      OmniAuth.config.before_request_phase = lambda do |env|
        previous.call(env) if previous.respond_to?(:call)
        RecordingStudioUser::ReturnTo.remember_rack(env)
      end
    end
  end
end
