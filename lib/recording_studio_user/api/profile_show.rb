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
        Serialize.profile(load_user!, actor: Access.actor_for(context))
      end

      private

      attr_reader :context

      def load_user!
        if Access.public_api?(context)
          Access.authorize_own_profile!(context, role: :view)
        else
          Show.new(context).load_user!
        end
      end
    end
  end
end
