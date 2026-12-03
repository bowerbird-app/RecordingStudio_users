# frozen_string_literal: true

module RecordingStudioUser
  module Api
    module Params
      module_function

      def profile_update_attributes(context)
        hash = request_hash(context)
        reject_email_update!(hash)
        hash.slice(:first_name, :last_name)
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
        }
      end
    end
  end
end
