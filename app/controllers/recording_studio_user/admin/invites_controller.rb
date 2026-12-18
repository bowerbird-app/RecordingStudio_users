# frozen_string_literal: true

module RecordingStudioUser
  module Admin
    class InvitesController < ApplicationController
      include RecordingStudioAdmin::AdminActionAuditing

      rescue_from RecordingStudioAdmin::AuthorizationFailed, with: :render_forbidden
      rescue_from RecordingStudioAdmin::DefinitionNotFound, with: :render_forbidden

      before_action :authenticate_user!
      before_action :authorize_users_admin!
      before_action :prepare_invite

      def new; end

      def create
        return render_otp_required unless RecordingStudioUser::Invite.otp_sign_in_enabled?
        return render_invalid unless @invite.valid?

        perform_recording_studio_admin_action!(
          "recording_studio_user_invites",
          :create,
          current_user
        ) { deliver_invite }
      end

      private

      def deliver_invite
        result = RecordingStudioUser.invite_user!(
          email: @invite.email,
          first_name: @invite.first_name,
          last_name: @invite.last_name
        )
        return redirect_to(users_screen_path, notice: sent_notice) if result.ok?

        @invite.errors.add(:email, invite_error(result.error))
        render :new, status: :unprocessable_entity
        false
      end

      def prepare_invite
        @invite = InviteForm.from(params[:invite])
        @users_screen_path = users_screen_path
        @otp_sign_in_enabled = RecordingStudioUser::Invite.otp_sign_in_enabled?
      end

      def render_invalid
        render :new, status: :unprocessable_entity
      end

      def render_otp_required
        @invite.errors.add(:base, t("recording_studio_user.admin.invites.otp_required"))
        render :new, status: :unprocessable_entity
      end

      def render_forbidden
        head :forbidden
      end

      def sent_notice
        t("recording_studio_user.admin.invites.sent")
      end

      def invite_error(code)
        key = code == :already_confirmed ? "already_has_an_account" : "email_invalid"
        t("recording_studio_user.admin.invites.#{key}")
      end

      def users_screen_path
        RecordingStudioAdmin::Engine.routes.url_helpers.screen_path("recording_studio_users")
      end

      def authorize_users_admin!
        RecordingStudioAdmin::Authorization.authorize!(authorization_context)
        RecordingStudioAdmin::BlastRadius.authorize!(
          RecordingStudioUser::Admin::UsersSection,
          context: authorization_context,
          label: "Users administration"
        )
      end

      def authorization_context
        RecordingStudioAdmin::Context.new(
          params: params.to_unsafe_h,
          current_actor: current_user,
          controller: self,
          routes: main_app,
          view_context: view_context
        )
      end

      def recording_studio_admin_context
        authorization_context
      end
    end
  end
end
