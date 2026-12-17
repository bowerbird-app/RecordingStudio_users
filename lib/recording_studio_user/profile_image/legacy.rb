# frozen_string_literal: true

module RecordingStudioUser
  module ProfileImage
    module_function

    def legacy_avatar(recording)
      recording.images(per_page: 20).detect { |image| image.recordable.slot.blank? }
    end

    def claim_legacy_slot!(existing, slot, actor)
      return existing unless legacy_slot?(existing)

      rewrite_legacy_slot!(existing, slot, actor)
    end

    def rewrite_legacy_slot!(existing, slot, actor)
      root = existing.root_recording
      raise ArgumentError, "Profile recording is missing" if root.blank?

      blob = attached_blob(existing)
      root.revise(existing, actor: actor) do |attachment|
        attachment.slot = slot.to_s
        attachment.file.attach(blob) if blob
      end
      existing.reload
    end

    def accept_legacy_blob!(existing, recording, signed_blob_id, actor, slot)
      return unless legacy_slot?(existing)

      RecordingStudioAttachable::DirectUpload.accept!(
        signed_blob_id, recording: recording, actor: actor, slot: slot
      )
    end

    def authorize_remove!(existing, actor)
      RecordingStudioAttachable::Authorization.authorize!(
        action: :remove, actor: actor, recording: existing.parent_recording
      )
    end

    def attached_blob(existing)
      file = existing.recordable.file
      file.blob if file.attached?
    end

    def legacy_slot?(existing)
      existing.recordable.slot.blank?
    end

    def remove_existing!(existing, actor, slot)
      RecordingStudio::Recording.transaction do
        claimed = claim_legacy_slot!(existing, slot, actor)
        RecordingStudioAttachable::Services::RemoveAttachment.call(
          attachment_recording: claimed, actor: actor, slot: slot
        )
      end
    end

    def slot_name(slot)
      slot.to_s == BACKGROUND_SLOT ? "Cover" : "Profile"
    end
  end
end
