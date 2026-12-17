# frozen_string_literal: true

module RecordingStudioUser
  # Public photo and cover helpers. Writes go through ProfileImage.
  module ProfileImages
    def profile_image_recording_for(user)
      ProfileImage.recording_for(user)
    end

    def attach_profile_image!(...) = ProfileImage.attach!(...)

    def replace_profile_image!(...) = ProfileImage.replace!(...)

    def assign_profile_image!(...) = ProfileImage.assign_signed!(...)

    def remove_profile_image!(...) = ProfileImage.remove!(...)

    def profile_background_image_recording_for(user)
      ProfileImage.recording_for(user, slot: ProfileImage::BACKGROUND_SLOT)
    end

    def attach_profile_background_image!(user, io:, filename:, content_type:, actor: nil)
      ProfileImage.attach!(user, io:, filename:, content_type:, actor:, slot: ProfileImage::BACKGROUND_SLOT)
    end

    def replace_profile_background_image!(user, io:, filename:, content_type:, actor: nil)
      ProfileImage.replace!(user, io:, filename:, content_type:, actor:, slot: ProfileImage::BACKGROUND_SLOT)
    end

    def assign_profile_background_image!(user, signed_blob_id:, actor: nil)
      ProfileImage.assign_signed!(user, signed_blob_id:, actor:, slot: ProfileImage::BACKGROUND_SLOT)
    end

    def remove_profile_background_image!(user, actor: nil)
      ProfileImage.remove!(user, actor:, slot: ProfileImage::BACKGROUND_SLOT)
    end
  end
end
