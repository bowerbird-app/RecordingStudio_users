# frozen_string_literal: true

module RecordingStudioUser
  module Api
    module Registration
      module_function

      def register_profile_show!
        register_profile_endpoints!(
          PROFILE_SHOW_ENDPOINT,
          http_verb: :get,
          handler: ProfileShow,
          summary: "Show a profile"
        )
      end

      def register_profile_update!
        register_profile_endpoints!(
          PROFILE_UPDATE_ENDPOINT,
          http_verb: :patch,
          handler: ProfileUpdate,
          summary: "Update a profile",
          input_contract: Params.profile_update_input_contract,
          required_role: :edit
        )
      end

      def register_profile_endpoints!(name, http_verb:, handler:, summary:, input_contract: nil, required_role: nil)
        shared = { http_verb:, path: PROFILE_PATH, handler:, summary:, input_contract:,
                   scope_id: false, required_role: }
        [USERS_API, PUBLIC_API].each do |api|
          register_users_endpoint!(name, api: api, description: profile_description(name, api), **shared)
        end
      end

      def profile_description(name, api)
        if name == PROFILE_SHOW_ENDPOINT
          profile_show_description(api)
        else
          profile_update_description(api)
        end
      end

      def profile_show_description(api = USERS_API)
        if api.to_sym == PUBLIC_API
          "Name, avatar, and email for the caller's own People-directory profile. " \
            "This is how they appear to others, not account settings like time zone. " \
            "When profile phone numbers are enabled, show_phone_number is included. " \
            "phone_number is included only when they show it."
        else
          "Name, avatar, and email for a person in the People directory. Requires view access to the admin area. " \
            "When profile phone numbers are enabled, show_phone_number is included. " \
            "phone_number is included only when that person shows it."
        end
      end

      def profile_update_description(api = USERS_API)
        if api.to_sym == PUBLIC_API
          "Changes given and family name on the caller's own People-directory profile. " \
            "The profile must already exist. Email is shown but not writable — sending email returns 422. " \
            "Does not change the photo. When profile phone numbers are enabled, " \
            "phone_country, phone_number, and show_phone_number can be saved."
        else
          "Updates given and family name. Email cannot be changed. Requires edit access to the admin area. " \
            "When profile phone numbers are enabled, phone_country, phone_number, and show_phone_number can be saved."
        end
      end
    end
  end
end
