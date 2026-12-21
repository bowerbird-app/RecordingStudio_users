# frozen_string_literal: true

module RecordingStudioUser
  module Admin
    class ImpersonationsController < ApplicationController
      # AdminRoot is the host's current root. Engine controllers do not inherit
      # the host before_action that resolves it, so Authorization would treat
      # the root as unset and allow a site admin who had switched away.
      if defined?(RecordingStudio::RootSwitchable::ControllerSupport)
        include RecordingStudio::RootSwitchable::ControllerSupport

        skip_recording_studio_root_resolution only: :destroy
      end

      rescue_from RecordingStudioAdmin::AuthorizationFailed, with: :render_forbidden
      rescue_from RecordingStudioAdmin::DefinitionNotFound, with: :render_forbidden
      rescue_from ActiveRecord::RecordNotFound, with: :render_not_found
      rescue_from RecordingStudioUser::Impersonation::ExternalPath, with: :render_external_path
      rescue_from Pretender::Error, with: :render_not_found

      before_action :require_impersonation_enabled!, only: :create
      before_action :authenticate_user!, only: :create
      before_action :authorize_start!, only: :create
      before_action :reject_nested_impersonation!, only: :create
      before_action :require_impersonating!, only: :destroy

      def create
        target = RecordingStudioUser.config.user_class.find(params[:user_id])
        return head :forbidden if target == true_user

        redirect_to RecordingStudioUser::Impersonation.start!(self, target)
      end

      def destroy
        redirect_to RecordingStudioUser::Impersonation.stop!(self)
      end

      private

      def require_impersonation_enabled!
        head :not_found unless RecordingStudioUser.config.impersonation_enabled?
      end

      def require_impersonating!
        head :not_found unless impersonating_user?
      end

      def reject_nested_impersonation!
        head :forbidden if impersonating_user?
      end

      def render_forbidden
        head :forbidden
      end

      def render_not_found
        head :not_found
      end

      def render_external_path
        head :unprocessable_entity
      end

      def authorize_start!
        RecordingStudioAdmin::Authorization.authorize!(authorization_context)
        RecordingStudioAdmin::BlastRadius.authorize!(
          RecordingStudioUser::Admin::UsersScreen,
          context: authorization_context
        )
      end

      def authorization_context
        RecordingStudioAdmin::Context.new(
          params: params.to_unsafe_h,
          current_actor: true_user,
          controller: self,
          routes: main_app,
          view_context: view_context
        )
      end
    end
  end
end
