# frozen_string_literal: true

module RecordingStudioUser
  module Api
    module Access
      module_function

      def admin_root_recording
        return unless defined?(RecordingStudioAccessible)

        RecordingStudioAccessible.admin_root
      end

      def actor_for(context)
        context&.access_grant&.actor
      end

      def can_edit?(context)
        authorized_on_admin_root?(context, :edit)
      end

      def can_view?(context)
        authorized_on_admin_root?(context, :view)
      end

      def authorize_edit!(context)
        return if can_edit?(context)

        deny!
      end

      def authorize_view!(context)
        return if can_view?(context)

        deny!
      end

      def public_api?(context)
        named_api(context).to_s == "public"
      end

      def authorize_own_profile!(context, role:)
        user = Users.find!(context)
        deny! unless own_profile?(context, user)
        authorize_profile_recording!(user, role)
        user
      end

      def deny!
        raise RecordingStudioApi::AuthorizationError,
              "API access grant is not authorized for this capability"
      end

      def authorized_on_admin_root?(context, role)
        actor = actor_for(context)
        return false if actor.blank? || !defined?(RecordingStudioAccessible)

        RecordingStudioAccessible.admin?(actor: actor, role: role)
      end

      def named_api(context)
        return unless context
        return context.api_key if context.respond_to?(:api_key) && context.api_key.present?

        client = context.api_client if context.respond_to?(:api_client)
        client.api_key if client.respond_to?(:api_key)
      end

      def own_profile?(context, user)
        subject = profile_owner(context)
        subject.present? && subject == user
      end

      def profile_owner(context)
        grant = context&.access_grant
        return unless grant
        return grant.owner if grant.respond_to?(:owner)

        grant.actor
      end

      def authorize_profile_recording!(user, role)
        return unless defined?(RecordingStudioAccessible)

        recording = RecordingStudioUser.profile_recording_for(user)
        return if recording.blank?

        return if RecordingStudioAccessible.authorized?(actor: user, recording: recording, role: role)

        deny!
      end
    end
  end
end
