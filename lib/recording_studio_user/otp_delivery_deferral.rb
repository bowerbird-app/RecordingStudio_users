# frozen_string_literal: true

module RecordingStudioUser
  module OtpDeliveryDeferral
    HOLDING = :recording_studio_user_holding_otp_deliveries
    HELD = :recording_studio_user_held_otp_deliveries
    PENDING = :recording_studio_user_pending_otp_deliveries

    class << self
      def holding?
        Thread.current[HOLDING] == true
      end

      def defer(&block)
        with_held do |held|
          result = block.call
          Thread.current[PENDING] = result ? held : nil
          result
        end
      end

      def schedule(&block)
        raise ArgumentError, "send block is required" unless block

        if holding?
          Thread.current[HELD] << block
        else
          block.call
        end
      end

      def flush!
        blocks = Thread.current[PENDING]
        Thread.current[PENDING] = nil
        Array(blocks).each(&:call)
      end

      def discard!
        Thread.current[PENDING] = nil
        Thread.current[HOLDING] = nil
        Thread.current[HELD] = nil
      end

      private

      def with_held(&block)
        previous_holding = Thread.current[HOLDING]
        previous_held = Thread.current[HELD]
        held = []
        Thread.current[HOLDING] = true
        Thread.current[HELD] = held
        block.call(held)
      ensure
        Thread.current[HOLDING] = previous_holding
        Thread.current[HELD] = previous_held
      end
    end
  end
end
