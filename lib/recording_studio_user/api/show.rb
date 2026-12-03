# frozen_string_literal: true

module RecordingStudioUser
  module Api
    class Show
      def self.call(context)
        new(context).call
      end

      def initialize(context)
        @context = context
      end

      def call
        Serialize.user(load_user!)
      end

      def load_user!
        Access.authorize_view!(context)
        Users.find!(context)
      end

      private

      attr_reader :context
    end
  end
end
