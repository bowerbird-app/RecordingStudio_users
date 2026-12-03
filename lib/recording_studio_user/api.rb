# frozen_string_literal: true

require "active_record"
require_relative "api/access"
require_relative "api/errors"
require_relative "api/params"
require_relative "api/params/profile"
require_relative "api/query"
require_relative "api/serialize"
require_relative "api/users"
require_relative "api/profile_revision"
require_relative "api/index"
require_relative "api/show"
require_relative "api/create"
require_relative "api/update"
require_relative "api/profile_show"
require_relative "api/profile_update"
require_relative "api/registration"
require_relative "api/registration/profile"

module RecordingStudioUser
  module Api
    USERS_API = :operations
    PUBLIC_API = :public
    USERS_INDEX_ENDPOINT = :users
    USERS_CREATE_ENDPOINT = :users_create
    USERS_SHOW_ENDPOINT = :users_show
    USERS_UPDATE_ENDPOINT = :users_update
    PROFILE_SHOW_ENDPOINT = :profile_show
    PROFILE_UPDATE_ENDPOINT = :profile_update
    USERS_PATH = "users"
    USER_PATH = "users/:id"
    PROFILE_PATH = "users/:id/profile"

    class << self
      def register!
        return unless recording_studio_api_available?

        Registration.register!
        true
      end

      def recording_studio_api_available?
        defined?(RecordingStudioApi) &&
          RecordingStudioApi.respond_to?(:register_endpoint)
      end
    end
  end
end
