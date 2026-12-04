# frozen_string_literal: true

module RecordingStudioUser
  module Services
    class IssueOtp
      Result = Struct.new(:challenge, :status, keyword_init: true) do
        def self.issued(challenge)
          new(challenge: challenge, status: :issued)
        end

        def self.throttled
          new(status: :throttled)
        end

        def self.suppressed
          new(status: :suppressed)
        end

        def challenge_id
          challenge&.id
        end

        def issued?
          status == :issued
        end

        def throttled?
          status == :throttled
        end

        def suppressed?
          status == :suppressed
        end
      end
    end
  end
end
