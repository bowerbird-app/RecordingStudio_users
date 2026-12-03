# frozen_string_literal: true

module RecordingStudioUser
  module Api
    module Registration
      module_function

      def register_profile_show!
        register_users_endpoint!(
          PROFILE_SHOW_ENDPOINT,
          http_verb: :get,
          path: PROFILE_PATH,
          handler: ProfileShow,
          summary: "Show a profile",
          description: profile_show_description,
          scope_id: false
        )
      end

      def register_profile_update!
        register_users_endpoint!(
          PROFILE_UPDATE_ENDPOINT,
          http_verb: :patch,
          path: PROFILE_PATH,
          handler: ProfileUpdate,
          summary: "Update a profile",
          description: profile_update_description,
          input_contract: Params.profile_update_input_contract,
          scope_id: false, required_role: :edit
        )
      end

      def profile_show_description
        "Name, avatar, and email for a person in the People directory. Requires view access to the admin area."
      end

      def profile_update_description
        "Updates given and family name. Email cannot be changed. Requires edit access to the admin area."
      end
    end
  end
end
