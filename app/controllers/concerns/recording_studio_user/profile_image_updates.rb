# frozen_string_literal: true

module RecordingStudioUser
  # Applies the photo and cover fields on Edit Profile.
  module ProfileImageUpdates
    extend ActiveSupport::Concern

    private

    def apply_profile_image!
      apply_image_field(:profile_image, :assign_profile_image!, :replace_profile_image!, :remove_profile_image!)
    end

    def apply_profile_background_image!
      apply_image_field(
        :profile_background_image,
        :assign_profile_background_image!,
        :replace_profile_background_image!,
        :remove_profile_background_image!
      )
    end

    def apply_image_field(key, assign_method, replace_method, remove_method)
      blob_id = image_param(key, :signed_blob_id)
      upload = image_upload(key)
      return write_signed_image!(assign_method, blob_id) if blob_id.present?
      return write_uploaded_image!(replace_method, upload) if upload
      return unless image_param(key, :remove) == "1"

      RecordingStudioUser.public_send(remove_method, current_user, actor: current_user)
    end

    def write_signed_image!(method_name, blob_id)
      RecordingStudioUser.public_send(method_name, current_user, signed_blob_id: blob_id, actor: current_user)
    end

    def write_uploaded_image!(method_name, upload)
      RecordingStudioUser.public_send(
        method_name,
        current_user,
        io: upload,
        filename: upload.original_filename,
        content_type: upload.content_type,
        actor: current_user
      )
    end

    def image_upload(key)
      file = params.dig(key, :file)
      return unless file.respond_to?(:original_filename)
      return if file.original_filename.blank?

      file
    end

    def image_param(key, field)
      image = params[key]
      return if image.blank?

      image[field].to_s.strip.presence
    end
  end
end
