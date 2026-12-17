# frozen_string_literal: true

require "recording_studio_user/profile_image/blobs"

module RecordingStudioUser
  # Public helpers for the avatar and cover images under a Profile recording.
  module ProfileImage
    AVATAR_SLOT = "avatar"
    BACKGROUND_SLOT = "background"

    module_function

    def recording_for(user, slot: AVATAR_SLOT)
      image_on(Directory.profile_recording_for(user), slot)
    end

    def image_on(recording, slot)
      return if recording.blank?

      found = recording.attachment(slot: slot)
      return found if found
      return unless slot.to_s == AVATAR_SLOT

      legacy_avatar(recording)
    end

    def attach!(user, io:, filename:, content_type:, actor: nil, slot: AVATAR_SLOT)
      recording = require_profile_recording!(user)
      existing = image_on(recording, slot)
      return existing if existing.present?

      import!(recording, io:, filename:, content_type:, actor: actor || user, slot: slot)
    end

    def assign_signed!(user, signed_blob_id:, actor: nil, slot: AVATAR_SLOT)
      recording = require_profile_recording!(user)
      actor ||= user
      existing = image_on(recording, slot)
      result = if existing.present?
                 swap_signed!(existing, recording, signed_blob_id, actor, slot)
               else
                 upload_signed!(recording, signed_blob_id, actor, slot)
               end
      finish!(result)
    end

    def remove!(user, actor: nil, slot: AVATAR_SLOT)
      existing = recording_for(user, slot: slot)
      return if existing.blank?

      actor ||= user
      authorize_remove!(existing, actor)
      finish!(remove_existing!(existing, actor, slot))
    end

    def replace!(user, io:, filename:, content_type:, actor: nil, slot: AVATAR_SLOT)
      recording = require_profile_recording!(user)
      existing = image_on(recording, slot)
      actor ||= user
      return import!(recording, io:, filename:, content_type:, actor: actor, slot: slot) if existing.blank?

      replace_existing!(existing, io:, filename:, content_type:, actor: actor, slot: slot)
    end

    def require_profile_recording!(user)
      recording = Directory.profile_recording_for(user)
      raise ArgumentError, "Profile recording is missing" if recording.blank?

      recording
    end

    def replace_existing!(existing, io:, filename:, content_type:, actor:, slot:)
      owner = existing.parent_recording
      blob = Blobs.issued!(owner, io:, filename:, content_type:, actor:, slot:)
      signed_blob_id = RecordingStudioAttachable::DirectUpload.sign(blob)
      finish!(swap_file!(existing, signed_blob_id, actor, slot))
    end

    def swap_file!(existing, signed_blob_id, actor, slot)
      RecordingStudio::Recording.transaction do
        claimed = claim_legacy_slot!(existing, slot, actor)
        replace_signed!(claimed, signed_blob_id, actor, slot)
      end
    end

    def swap_signed!(existing, recording, signed_blob_id, actor, slot)
      accept_legacy_blob!(existing, recording, signed_blob_id, actor, slot)
      swap_file!(existing, signed_blob_id, actor, slot)
    end

    def replace_signed!(existing, signed_blob_id, actor, slot)
      RecordingStudioAttachable::Services::ReplaceAttachmentFile.call(
        attachment_recording: existing,
        signed_blob_id: signed_blob_id,
        actor: actor,
        slot: slot
      )
    end

    def upload_signed!(recording, signed_blob_id, actor, slot)
      RecordingStudioAttachable::Services::RecordAttachmentUpload.call(
        parent_recording: recording,
        signed_blob_id: signed_blob_id,
        actor: actor,
        name: slot_name(slot),
        slot: slot
      )
    end

    def finish!(result)
      return result.value if result.success?

      error = result.error
      raise error if error.is_a?(Exception)

      raise ArgumentError, error.to_s
    end

    def import!(recording, io:, filename:, content_type:, actor:, slot:)
      result = RecordingStudioAttachable::Services::ImportAttachment.call(
        parent_recording: recording,
        io: io,
        filename: filename,
        content_type: content_type,
        actor: actor,
        name: slot_name(slot),
        slot: slot
      )
      finish!(result)
    end
  end
end

require "recording_studio_user/profile_image/legacy"
