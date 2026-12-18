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
        attributes = Params.profile_update_attributes(context)
        update = Update.new(context)
        user = if Access.public_api?(context)
                 Access.authorize_own_profile!(context, role: :edit)
                 update.revise!(attributes)
               else
                 update.apply!(attributes)
               end
        Serialize.profile(user, actor: Access.actor_for(context))
      rescue ActiveRecord::RecordInvalid => e
        Errors.from_record_invalid(e)
      end

      private

      attr_reader :context
    end
  end
end
