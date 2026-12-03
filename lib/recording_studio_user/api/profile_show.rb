# frozen_string_literal: true

module RecordingStudioUser
  module Api
    class ProfileShow
      def self.call(context)
        new(context).call
      end

      def initialize(context)
        @context = context
      end

      def call
        Serialize.profile(Show.new(context).load_user!, actor: Access.actor_for(context))
      end

      private

      attr_reader :context
    end
  end
end
