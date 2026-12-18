# frozen_string_literal: true

module RecordingStudioUser
  module Api
    module Params
      module_function

      def profile_update_attributes(context)
        hash = request_hash(context)
        reject_email_update!(hash)
        hash.slice(*profile_update_keys)
      end

      def profile_update_input_contract
        { reject_unknown: true, fields: profile_update_input_fields }
      end

      def profile_update_input_fields
        {
          id: { type: :string, required: false, description: "Path parameter id." },
          email: {
            type: :string,
            required: false,
            description: "Not accepted. Sending email returns 422."
          },
          first_name: optional_string("Given name."),
          last_name: optional_string("Family name.")
        }.merge(phone_input_fields)
      end

      def profile_update_keys
        keys = %i[first_name last_name]
        return keys unless RecordingStudioUser.config.profile_phone_enabled?

        keys + Directory::PHONE_ATTRIBUTE_KEYS
      end

      def phone_input_fields
        return {} unless RecordingStudioUser.config.profile_phone_enabled?

        {
          phone_country: optional_string("ISO alpha-2 country code, such as AU. A blank number clears it."),
          phone_number: optional_string("National number or E.164. Blank clears the number and country."),
          show_phone_number: {
            type: :boolean,
            required: false,
            description: "When true, phone_number is included on the public profile."
          }
        }
      end
    end
  end
end
