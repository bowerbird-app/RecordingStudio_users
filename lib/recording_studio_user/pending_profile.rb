# frozen_string_literal: true

module RecordingStudioUser
  # Profile fields for a password sign-up that is still waiting on an email code.
  # The Profile recording and its owner grant are created from this hash once
  # the account is confirmed, then the hash is cleared.
  module PendingProfile
    module_function

    def store!(user, profile_attrs)
      user.update!(pending_profile_attributes: payload(profile_attrs))
    end

    def apply!(user)
      pending = read(user)
      return if pending.blank?

      RecordingStudioUser.record_profile!(user, actor: user, **attributes_for(user, pending))
      user.update!(pending_profile_attributes: nil)
    end

    def read(user)
      return unless user.respond_to?(:pending_profile_attributes)

      user.pending_profile_attributes
    end

    def payload(profile_attrs)
      attrs = profile_attrs.to_h.symbolize_keys
      {
        "first_name" => attrs[:first_name],
        "last_name" => attrs[:last_name],
        "time_zone" => attrs.key?(:time_zone) ? attrs[:time_zone] : "UTC",
        "additional_profile_attributes" => ProfileAttributes.filter(attrs[:additional_profile_attributes])
      }
    end

    def attributes_for(user, pending)
      data = pending.to_h.stringify_keys
      attrs = {
        first_name: data["first_name"],
        last_name: data["last_name"],
        time_zone: data.key?("time_zone") ? data["time_zone"] : "UTC",
        additional_profile_attributes: data["additional_profile_attributes"] || {}
      }
      return attrs if attrs[:first_name].present?

      Profile.default_attributes_for(user).merge(attrs.compact)
    end
  end
end
