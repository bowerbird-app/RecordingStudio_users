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
        user = Update.new(context).apply!(Params.profile_update_attributes(context))
        Serialize.profile(user, actor: Access.actor_for(context))
      end

      private

      attr_reader :context
    end
  end
end
