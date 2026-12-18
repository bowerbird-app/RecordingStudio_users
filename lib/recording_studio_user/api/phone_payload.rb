# frozen_string_literal: true

module RecordingStudioUser
  module Api
    # Phone keys for the two profile payloads.
    # Operations users always include the number. The profile payload includes
    # it only when the person shows it.
    module PhonePayload
      module_function

      def user_fields(profile)
        return {} unless RecordingStudioUser.config.profile_phone_enabled?

        {
          phone_country: profile&.phone_country,
          phone_number: profile&.phone_number,
          show_phone_number: profile&.show_phone_number? || false
        }
      end

      def profile_fields(profile)
        return {} unless RecordingStudioUser.config.profile_phone_enabled?

        visible = profile&.show_phone_number? || false
        fields = { show_phone_number: visible }
        return fields unless visible && profile&.phone_number.present?

        fields.merge(phone_country: profile.phone_country, phone_number: profile.phone_number)
      end
    end
  end
end
