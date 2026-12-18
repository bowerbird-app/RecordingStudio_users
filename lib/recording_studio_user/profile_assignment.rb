# frozen_string_literal: true

module RecordingStudioUser
  # Builds the block record_profile! yields to a Profile revision.
  class ProfileAssignment
    def self.for(user, attrs)
      new(user, attrs).to_proc
    end

    def initialize(user, attrs)
      @user = user
      @attrs = attrs
    end

    def to_proc
      lambda do |profile|
        assign_identity(profile)
        assign_phone(profile)
      end
    end

    private

    def assign_identity(profile)
      profile.user_id = @user.id
      profile.first_name = @attrs[:first_name]
      profile.last_name = @attrs[:last_name]
      profile.description = @attrs[:description] if @attrs.key?(:description)
      assign_zone_and_extras(profile)
    end

    def assign_zone_and_extras(profile)
      profile.time_zone = @attrs.key?(:time_zone) ? @attrs[:time_zone] : "UTC"
      profile.additional_profile_attributes = @attrs[:additional_profile_attributes] || {}
    end

    def assign_phone(profile)
      profile.phone_country = @attrs[:phone_country] if @attrs.key?(:phone_country)
      profile.phone_number = @attrs[:phone_number] if @attrs.key?(:phone_number)
      return unless @attrs.key?(:show_phone_number)

      profile.show_phone_number = Phone.cast_flag(@attrs[:show_phone_number])
    end
  end
end
