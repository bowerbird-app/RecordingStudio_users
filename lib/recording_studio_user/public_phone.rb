# frozen_string_literal: true

module RecordingStudioUser
  # The number other people may see. Nil unless phone numbers are enabled
  # and this profile shows the number.
  module PublicPhone
    def public_phone_for(record)
      return unless config.profile_phone_enabled?

      phone_record = phone_record_for(record)
      return unless phone_record&.show_phone_number?

      phone_record.phone_number.presence
    end

    def phone_record_for(record)
      return record if record.respond_to?(:phone_number) && record.respond_to?(:show_phone_number?)

      profile_for(record)
    end
  end
end
