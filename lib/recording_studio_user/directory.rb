# frozen_string_literal: true

require_relative "pending_profile"
require_relative "profile_memo"
require_relative "profile_owner"
require_relative "unconfirmed_user"

module RecordingStudioUser
  # Public write and lookup helpers for the shared People root and Profile snapshots.
  module Directory
    extend UnconfirmedUser

    PHONE_ATTRIBUTE_KEYS = %i[phone_country phone_number show_phone_number].freeze
    PROFILE_ATTRIBUTE_KEYS = (
      %i[first_name last_name description time_zone additional_profile_attributes] + PHONE_ATTRIBUTE_KEYS
    ).freeze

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
      ProfileMemo.fetch(user)
    end

    def create_user!(email:, password:, password_confirmation: nil, actor: nil, confirm: false, **attributes)
      profile_attrs = attributes.extract!(*PROFILE_ATTRIBUTE_KEYS)
      confirmation = password_confirmation.presence || password
      ActiveRecord::Base.transaction do
        create_devise_user!(email, password, confirmation, attributes, confirm: confirm).tap do |user|
          assign_created_profile!(user, actor, profile_attrs, confirm)
        end
      end
    end

    def record_profile!(user, actor: nil, **profile_attrs)
      extras = ProfileAttributes.merge(user, profile_attrs)
      assignment = profile_assignment(user, profile_attrs.merge(additional_profile_attributes: extras))
      recording = nil

      ActiveRecord::Base.transaction do
        recording = write_profile_recording(user, actor, assignment)
        unless ProfileAccess.authorized?(user, recording, role: :admin)
          ProfileOwner.bootstrap_profile_owner!(user, recording)
        end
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

    # A confirmed create records the Profile now. The new user is the writer
    # when the caller does not pass one. An unconfirmed create keeps the fields
    # until the email code succeeds.
    def assign_created_profile!(user, actor, profile_attrs, confirm)
      if confirm
        record_profile!(user, actor: actor || user, **profile_attrs)
      else
        PendingProfile.store!(user, profile_attrs)
      end
    end

    def profile_assignment(user, attrs)
      lambda do |profile|
        profile.user_id = user.id
        profile.first_name = attrs[:first_name]
        profile.last_name = attrs[:last_name]
        profile.description = attrs[:description] if attrs.key?(:description)
        profile.time_zone = attrs.key?(:time_zone) ? attrs[:time_zone] : "UTC"
        profile.additional_profile_attributes = attrs[:additional_profile_attributes] || {}
        assign_phone!(profile, attrs)
      end
    end

    def assign_phone!(profile, attrs)
      profile.phone_country = attrs[:phone_country] if attrs.key?(:phone_country)
      profile.phone_number = attrs[:phone_number] if attrs.key?(:phone_number)
      return unless attrs.key?(:show_phone_number)

      profile.show_phone_number = Phone.cast_flag(attrs[:show_phone_number])
    end
  end
end
