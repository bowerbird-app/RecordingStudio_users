# frozen_string_literal: true

module RecordingStudioUser
  module ProfilesHelper
    PROFILE_IMAGE_UPLOAD_CONTROLLER = "recording-studio-attachable--attachment-revision-upload"
    PROFILE_IMAGE_UPLOAD_OPTIONS = %i[
      allowed_content_types
      max_file_size
      image_processing_enabled
      image_processing_max_width
      image_processing_max_height
      image_processing_quality
    ].freeze

    def profile_display_name(user)
      RecordingStudioUser.display_name_for(user)
    end

    def profile_password_label(user)
      key = user.encrypted_password.present? ? "change_password" : "set_password"
      t("recording_studio_user.profile.#{key}")
    end

    def profile_locale_allowlisted?
      ProfileLocales.allowlisted?
    end

    def profile_language_options(profile)
      ProfileLocales.select_options(profile&.locale)
    end

    def profile_language_name(profile)
      ProfileLocales.label_for(profile&.locale)
    end

    def profile_image_recording(profile_recording)
      ProfileImage.image_on(profile_recording, ProfileImage::AVATAR_SLOT)
    end

    def profile_background_image_recording(profile_recording)
      ProfileImage.image_on(profile_recording, ProfileImage::BACKGROUND_SLOT)
    end

    # The file-button partial calls this from a Users view. Attachable only
    # mixes the helper into its own controllers.
    def recording_direct_uploads_path(recording, slot: nil)
      extras = {}
      extras[:slot] = slot if slot.present?
      recording_studio_attachable.recording_direct_uploads_path(recording, **extras)
    end

    def profile_image_accept
      types = profile_image_upload_options[:allowed_content_types]
      list = Array(types).join(",")
      list.presence || "image/*"
    end

    def profile_image_upload_data(recording, slot: ProfileImage::AVATAR_SLOT,
                                  signed_blob_field_name: "profile_image[signed_blob_id]",
                                  submit_from: :element)
      prefix = PROFILE_IMAGE_UPLOAD_CONTROLLER.tr("-", "_")
      values = profile_image_upload_values(recording, slot:, signed_blob_field_name:)
      base = {
        controller: PROFILE_IMAGE_UPLOAD_CONTROLLER,
        action: profile_image_upload_action(submit_from)
      }
      base.merge(values.compact.transform_keys { |key| :"#{prefix}_#{key}_value" })
    end

    def profile_image_preview_path(attachment_recording, variant: :square_med)
      return if attachment_recording.blank?

      attachment = attachment_recording.recordable
      return file_path(attachment_recording) unless resized_preview?(attachment, variant)

      attachable_routes.attachment_preview_file_path(attachment_recording, variant_name: variant)
    end

    private

    def file_path(attachment_recording)
      attachable_routes.attachment_file_path(attachment_recording)
    end

    # A named variant is served only when libvips can actually load. Otherwise
    # the preview route 500s, and booting must not require the library.
    def resized_preview?(attachment, variant)
      return false unless variant.present? && libvips_available?
      return false unless attachment.respond_to?(:preview_target_named) && attachment.file&.variable?

      attachment.preview_target_named(variant).present?
    end

    def libvips_available?
      return @libvips_available unless @libvips_available.nil?

      require "vips"
      @libvips_available = true
    rescue LoadError
      @libvips_available = false
    end

    def attachable_routes
      recording_studio_attachable
    end

    def profile_image_upload_action(submit_from)
      event = submit_from.to_sym == :window ? "submit@window" : "submit"
      "#{event}->#{PROFILE_IMAGE_UPLOAD_CONTROLLER}#handleSubmit"
    end

    def profile_image_upload_values(recording, slot:, signed_blob_field_name:)
      {
        direct_upload_url: recording_direct_uploads_path(recording, slot: slot),
        signed_blob_field_name: signed_blob_field_name,
        auto_submit: false,
        **profile_image_upload_options.except(:allowed_content_types)
      }
    end

    def profile_image_upload_options
      configured = RecordingStudio.capability_options(:attachable, for_type: "RecordingStudioUser::Profile").to_h
      PROFILE_IMAGE_UPLOAD_OPTIONS.index_with do |option|
        configured.fetch(option) { RecordingStudioAttachable.configuration.public_send(option) }
      end
    end
  end
end
