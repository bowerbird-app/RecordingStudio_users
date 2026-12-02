# frozen_string_literal: true

require_relative "pending_profile"
require_relative "unconfirmed_user"

module RecordingStudioUser
  # Public write and lookup helpers for the shared People root and Profile snapshots.
  module Directory
    extend UnconfirmedUser

    PROFILE_ATTRIBUTE_KEYS = %i[first_name last_name time_zone additional_profile_attributes].freeze

    module_function

    def people_recordable
      People.first || People.create!
    end

    def people_root(actor: nil)
      recordable = people_recordable
      RecordingStudio.root_recording_for(recordable) || create_people_root!(recordable, actor)
    end

    def profile_for(user)
      profile_recording_for(user)&.recordable
    end

    def profile_recording_for(user)
      return if user.blank? || !user.respond_to?(:id) || user.id.blank?

      RecordingStudio::Recording.find_by(
        recordable_type: Profile.name,
        recordable_id: Profile.where(user_id: user.id).select(:id),
        trashed_at: nil
      )
    end

    def create_user!(email:, password:, password_confirmation: nil, actor: nil, confirm: false, **attributes)
      profile_attrs = attributes.extract!(*PROFILE_ATTRIBUTE_KEYS)
      confirmation = password_confirmation.presence || password
      user = nil
      ActiveRecord::Base.transaction do
        user = create_devise_user!(email, password, confirmation, attributes, confirm: confirm)
        if confirm
          # The new user is the writer when the caller does not pass one. OmniAuth
          # sign-up has no signed-in Current.actor, and Recording Studio 6.5+
          # rejects that write. An explicit actor (staff API create) is kept.
          record_profile!(user, actor: actor || user, **profile_attrs)
        else
          PendingProfile.store!(user, profile_attrs)
        end
      end
      user
    end

    def record_profile!(user, actor: nil, **profile_attrs)
      extras = ProfileAttributes.merge(user, profile_attrs)
      assignment = profile_assignment(user, profile_attrs.merge(additional_profile_attributes: extras))
      recording = nil

      ActiveRecord::Base.transaction do
        recording = write_profile_recording(user, actor, assignment)
        bootstrap_profile_owner!(user, recording) unless ProfileAccess.authorized?(user, recording, role: :admin)
      end

      recording
    end

    def filtered_additional_profile_attributes(value)
      ProfileAttributes.filter(value)
    end

    def create_devise_user!(email, password, password_confirmation, attributes, confirm:)
      user = RecordingStudioUser.config.user_class.new(
        email: email,
        password: password,
        password_confirmation: password_confirmation,
        **devise_user_attributes(attributes)
      )
      apply_confirmation!(user, confirm)
      user.save!
      user
    end

    def devise_user_attributes(attributes)
      attrs = attributes.symbolize_keys
      return attrs unless RecordingStudioUser.config.user_class.column_names.include?("registered_with")

      attrs.merge(registered_with: "password")
    end

    def apply_confirmation!(user, confirm)
      if confirm && user.respond_to?(:skip_confirmation!)
        user.skip_confirmation!
      elsif user.respond_to?(:skip_confirmation_notification!)
        user.skip_confirmation_notification!
      end
    end

    def write_profile_recording(user, actor, assignment)
      recording = profile_recording_for(user)
      if recording
        people_root(actor: actor).revise(recording, actor: actor, &assignment)
      else
        people_root(actor: actor).record(Profile, actor: actor, &assignment)
      end
    end

    def create_people_root!(recordable, actor)
      RecordingStudio.create_root_recording!(recordable, actor: actor)
    rescue ActiveRecord::RecordNotUnique
      RecordingStudio.root_recording_for(recordable) || raise
    end
    private_class_method :create_people_root!

    def ensure_profile_owner!(user)
      recording = profile_recording_for(user)
      return if recording.nil?
      return if ProfileAccess.authorized?(user, recording, role: :admin)

      bootstrap_profile_owner!(user, recording)
    end

    def bootstrap_profile_owner!(user, recording)
      return unless RecordingStudioUser.access_eligible?(user)

      result = RecordingStudioAccessible.bootstrap_owner_access!(
        recording: recording,
        actor: user
      )
      raise result.error if result.failure?

      result.value
    end

    def profile_assignment(user, attrs)
      lambda do |profile|
        profile.user_id = user.id
        profile.first_name = attrs[:first_name]
        profile.last_name = attrs[:last_name]
        profile.time_zone = attrs.key?(:time_zone) ? attrs[:time_zone] : "UTC"
        profile.additional_profile_attributes = attrs[:additional_profile_attributes] || {}
      end
    end
  end
end
