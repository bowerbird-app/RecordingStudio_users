# frozen_string_literal: true

module RecordingStudioUser
  module Api
    class ProfileUpdate
      def self.call(context)
        new(context).call
      end

      def initialize(context)
        @context = context
      end

      def call
        user = revised_user(Params.profile_update_attributes(context))
        Serialize.profile(user, actor: Access.actor_for(context))
      rescue ActiveRecord::RecordInvalid => e
        Errors.from_record_invalid(e)
      end

      private

      def revised_user(attributes)
        update = Update.new(context)
        return update.apply!(attributes) unless Access.public_api?(context)

        Access.authorize_own_profile!(context, role: :edit)
        update.revise!(attributes)
      end

      attr_reader :context
    end
  end
end
