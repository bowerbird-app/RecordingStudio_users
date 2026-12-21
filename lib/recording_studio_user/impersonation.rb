# frozen_string_literal: true

require "active_support/concern"
require "pretender"

module RecordingStudioUser
  # Session impersonation. The signed-in admin stays the warden user (`true_user`).
  # `current_user` becomes the person they are viewing the app as.
  module Impersonation
    class ExternalPath < StandardError; end

    SESSION_KEY = :impersonated_user_id

    module ControllerMethods
      extend ActiveSupport::Concern

      included do
        prepend_before_action :recording_studio_user_prepare_impersonation
      end

      def impersonating_user?
        return false unless respond_to?(:true_user)

        true_user.present? && current_user.present? && current_user != true_user
      end

      private

      def recording_studio_user_prepare_impersonation
        RecordingStudioUser::Impersonation.prepare_request!
      end
    end

    module_function

    def install!
      install_controller!
      install_sign_out!
      install_pretender!
    end

    def prepare_request!
      install_pretender!(reload_routes: !ActionController::Base.method_defined?(:true_user))
    end

    def default_stop_path
      RecordingStudioAdmin::Engine.routes.url_helpers.screen_path("recording_studio_users")
    rescue StandardError
      "/admin/screens/recording_studio_users"
    end

    def start!(controller, target)
      actor = controller.true_user
      path = redirect_for(:start, target, controller)
      controller.impersonate_user(target)
      notify(controller, :on_impersonation_start, target, actor)
      path
    end

    def stop!(controller)
      impersonated = controller.current_user
      actor = controller.true_user
      path = redirect_for(:stop, actor, controller)
      controller.stop_impersonating_user
      notify(controller, :on_impersonation_stop, impersonated, actor)
      path
    end

    def find_user(id)
      RecordingStudioUser.config.user_class.find_by(id: id)
    end

    def install_controller!
      return if ActionController::Base.include?(ControllerMethods)

      ActionController::Base.include ControllerMethods
      return if ActionController::Base._helper_methods.include?(:impersonating_user?)

      ActionController::Base.helper_method :impersonating_user?
    end

    def install_pretender!(reload_routes: false)
      return if ActionController::Base.method_defined?(:true_user)
      return unless current_user_ready?(reload_routes)

      ActionController::Base.impersonates :user, with: method(:find_user)
    end

    def install_sign_out!
      return if @sign_out_hook
      return unless defined?(Warden::Manager)

      Warden::Manager.before_logout { |*args| clear_impersonation_session(args) }
      @sign_out_hook = true
    end

    def clear_impersonation_session(args)
      auth = args.find { |arg| arg.respond_to?(:request) }
      session = auth&.request&.session
      return unless session

      session.delete(SESSION_KEY)
      session.delete(SESSION_KEY.to_s)
    end

    def current_user_ready?(reload_routes)
      return false unless defined?(Devise)
      return false unless defined?(ActionController::Base)

      Devise.reload_routes_unless_loaded if reload_routes && Devise.respond_to?(:reload_routes_unless_loaded)
      ActionController::Base.method_defined?(:current_user)
    end

    def redirect_for(direction, person, controller)
      raw = destination(direction)
      raw = raw.call(person, controller) if raw.respond_to?(:call)
      path = RecordingStudioUser::ReturnTo.accept(raw.to_s)
      raise ExternalPath unless path

      path
    end

    def destination(direction)
      config = RecordingStudioUser.config
      direction == :start ? config.after_impersonate_path : config.after_stop_impersonating_path
    end

    def notify(controller, name, impersonated, actor)
      hook = RecordingStudioUser.config.public_send(name)
      return unless hook

      hook.call(true_user: actor, impersonated_user: impersonated, controller: controller)
    end
  end
end
