# frozen_string_literal: true

module RecordingStudioUser
  module Api
    class Update
      include ProfileRevision

      def self.call(context)
        new(context).call
      end

      def initialize(context)
        @context = context
      end

      def call
        Serialize.user(apply!(Params.update_attributes(context)))
      rescue ActiveRecord::RecordInvalid => e
        Errors.from_record_invalid(e)
      end

      def apply!(attributes)
        Access.authorize_edit!(context)
        revise!(attributes)
      end

      def revise!(attributes)
        user = Users.find!(context)
        revise_profile!(user, attributes)
        user.reload
      end

      private

      attr_reader :context

      def revise_profile!(user, attributes)
        assignment = profile_revision(user, attributes)
        return if assignment.nil?

        Directory.record_profile!(user, actor: Access.actor_for(context), **assignment)
        user.touch
      end
    end
  end
end
