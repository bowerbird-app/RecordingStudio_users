# frozen_string_literal: true

module RecordingStudioUser
  module Api
    module Serialize
      SECRET_ATTRIBUTE_NAMES = %w[
        encrypted_password
        password
        password_confirmation
        reset_password_token
        reset_password_sent_at
        remember_created_at
        remember_token
        confirmation_token
        confirmation_sent_at
        unlock_token
        encrypted_otp_secret
        otp_secret
        consumed_timestep
        otp_backup_codes
      ].freeze

      module_function

      def user(record)
        payload = user_payload(record)
        assert_no_secrets!(payload)
        payload
      end

      def profile(record, actor:)
        payload = profile_payload(record, actor: actor)
        assert_no_secrets!(payload)
        payload
      end

      def user_payload(record)
        timestamps(record)
          .merge(identity_fields(record))
          .merge(profile_fields(Directory.profile_for(record)))
      end

      def profile_payload(record, actor:)
        identity = identity_fields(record)
        fields = profile_fields(Directory.profile_for(record))
        {
          first_name: fields[:first_name],
          last_name: fields[:last_name],
          email: identity[:email],
          avatar: avatar_payload(record, actor: actor)
        }.merge(profile_phone_fields(Directory.profile_for(record)))
      end

      def avatar_payload(record, actor:)
        return unless defined?(RecordingStudioAttachable) &&
                      RecordingStudioAttachable.respond_to?(:attachment_payload)

        recording = RecordingStudioUser.profile_image_recording_for(record)
        return if recording.blank?

        RecordingStudioAttachable.attachment_payload(recording, actor: actor)
      end

      def identity_fields(record)
        {
          id: record.id,
          email: record.email,
          registered_with: registered_with(record),
          identity_providers: identity_provider_names(record)
        }
      end

      def profile_fields(profile)
        extras = ProfileAttributes.filter(profile&.additional_profile_attributes)
        {
          first_name: profile&.first_name,
          last_name: profile&.last_name,
          time_zone: profile&.time_zone,
          additional_profile_attributes: extras
        }.merge(user_phone_fields(profile))
      end

      # Site admins read this on the operations users payload, including a
      # number the person has chosen to hide.
      def user_phone_fields(profile)
        return {} unless RecordingStudioUser.config.profile_phone_enabled?

        {
          phone_country: profile&.phone_country,
          phone_number: profile&.phone_number,
          show_phone_number: profile&.show_phone_number? || false
        }
      end

      # Public profile payload is how the person appears to others.
      # The number is included only when they show it. The switch is included
      # so the owner can read it back.
      def profile_phone_fields(profile)
        return {} unless RecordingStudioUser.config.profile_phone_enabled?

        visible = profile&.show_phone_number? || false
        fields = { show_phone_number: visible }
        return fields unless visible && profile&.phone_number.present?

        fields.merge(phone_country: profile.phone_country, phone_number: profile.phone_number)
      end

      def timestamps(record)
        fields = {
          confirmed_at: timestamp(record, :confirmed_at),
          created_at: timestamp(record, :created_at),
          updated_at: timestamp(record, :updated_at)
        }
        fields[:invited_at] = record.invited_at if record.respond_to?(:invited_at)
        fields
      end

      def collection(records, meta:)
        { records: records.map { |record| user(record) }, meta: meta }
      end

      def identity_provider_names(record)
        return [] unless record.respond_to?(:identities)

        identities = record.identities
        identities = identities.order(:provider) if identities.respond_to?(:order)
        identities.filter_map { |identity| identity.provider.to_s.presence }
      end

      def registered_with(record)
        return unless record.respond_to?(:registered_with)

        record.registered_with
      end

      def timestamp(record, attribute)
        return unless record.respond_to?(attribute)

        record.public_send(attribute)
      end

      def assert_no_secrets!(payload)
        leaked = SECRET_ATTRIBUTE_NAMES.select { |name| payload.key?(name.to_sym) || payload.key?(name) }
        raise "Refusing to serialize secret user fields: #{leaked.join(', ')}" if leaked.any?
      end
    end
  end
end
