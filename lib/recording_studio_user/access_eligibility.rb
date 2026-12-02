# frozen_string_literal: true

module RecordingStudioUser
  # Confirmed users of the configured class may hold access. Every other actor
  # may. Sign-in locks and Devise lockable do not count. The return is always
  # true or false: Accessible treats any other return as ineligible.
  module AccessEligibility
    ACCESSOR_FILE = "recording_studio_accessible/configuration.rb"

    module_function

    def eligible?(actor)
      return true unless configured_user?(actor)

      actor.confirmed? == true
    end

    # Accessible's own default is a lambda in its configuration file. A host
    # assignment lives somewhere else, including an initializer, and is kept.
    # Assign again from config.after_initialize to replace this gem's rule.
    def install!
      return unless defined?(RecordingStudioAccessible)

      configuration = RecordingStudioAccessible.configuration
      return unless accessible_default?(configuration.access_actor_eligible)

      configuration.access_actor_eligible = ->(actor) { RecordingStudioUser.access_eligible?(actor) }
    end

    def configured_user?(actor)
      user_class = RecordingStudioUser.config.user_class
      actor.is_a?(user_class)
    rescue ArgumentError, NameError
      false
    end

    def accessible_default?(callable)
      return false unless callable.respond_to?(:source_location)

      file, = callable.source_location
      file.to_s.end_with?(ACCESSOR_FILE)
    end
  end
end
