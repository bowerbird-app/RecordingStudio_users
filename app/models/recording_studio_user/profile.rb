# frozen_string_literal: true

module RecordingStudioUser
  class Profile < ApplicationRecord
    self.table_name = "recording_studio_user_profiles"

    ALLOWED_PARENT_TYPES = ["RecordingStudioUser::People"].freeze
    ATTACHABLE_OPTIONS = {
      allowed_content_types: ["image/*"],
      enabled_attachment_kinds: %i[image],
      max_file_count: 1,
      slots: {
        avatar: { cardinality: :one },
        background: { cardinality: :one }
      }
    }.freeze

    recording_studio_recordable label: "Profile",
                                root: false,
                                allowed_parent_types: ALLOWED_PARENT_TYPES
    RecordingStudio.enable_capability(:accessible, on: self)
    include RecordingStudio::Capabilities::Attachable.to(**ATTACHABLE_OPTIONS)

    belongs_to :user, class_name: "User", inverse_of: false

    validates :first_name, presence: true
    validates :description, length: { maximum: 500 }, allow_blank: true
    validates :time_zone, inclusion: { in: ->(_record) { ActiveSupport::TimeZone.all.map(&:name) } },
                          allow_blank: true
    validate :phone_must_be_known

    normalizes :description, with: ->(value) { value.to_s.strip.presence }

    before_validation :normalize_phone

    before_create { self.created_at ||= Time.current }

    # Registration asks for an email before any name, so a new profile starts
    # from the email local part until the person edits it.
    def self.default_attributes_for(user)
      local = user.email.to_s.split("@").first.to_s
      { first_name: local.presence || "Account", last_name: "Member", time_zone: "UTC" }
    end

    def additional_profile_attributes
      super || {}
    end

    def locale
      additional_profile_attributes[ProfileLocales::PROFILE_KEY].presence
    end

    def phone_number_for_input
      Phone.input_value(phone_country, phone_number)
    end

    private

    def normalize_phone
      strip_phone_fields
      return clear_phone if phone_number.blank?

      apply_normalized_phone
    end

    def strip_phone_fields
      self.phone_country = phone_country.to_s.strip.upcase.presence
      self.phone_number = phone_number.to_s.strip.presence
    end

    def clear_phone
      self.phone_number = nil
      self.phone_country = nil
    end

    def apply_normalized_phone
      normalized = Phone.normalize(phone_country, phone_number)
      return unless normalized

      self.phone_country = normalized.country
      self.phone_number = normalized.e164
    end

    def phone_must_be_known
      return if phone_number.blank?

      self.phone_country = nil if phone_country.blank?
      return if Phone.normalize(phone_country, phone_number)

      add_phone_errors
    end

    def add_phone_errors
      add_phone_country_error
      errors.add(:phone_number, I18n.t("recording_studio_user.profile.errors.phone_number"))
    end

    def add_phone_country_error
      return if Phone.find_country(phone_country)

      errors.add(:phone_country, I18n.t("recording_studio_user.profile.errors.phone_country"))
    end
  end
end
