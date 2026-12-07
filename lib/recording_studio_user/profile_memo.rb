# frozen_string_literal: true

module RecordingStudioUser
  # Kept Profile recording for each user, for this request only.
  #
  # ActiveSupport::CurrentAttributes clears the hash when the request ends.
  # A record, revise, or revert drops that user's entry so the next read
  # loads the snapshot the recording points at now. Profile rows are immutable,
  # so a name change is one of those writes.
  #
  # A request pushes its own CurrentAttributes instance and restores the
  # previous one when it finishes. The generation lives on the thread, so a
  # write still invalidates a copy that gets restored.
  class ProfileMemo < ActiveSupport::CurrentAttributes
    attribute :by_user_id

    class << self
      def fetch(user)
        return if anonymous?(user)

        key = user.id
        remembered = by_user_id
        if remembered&.key?(key)
          entry = remembered[key]
          return entry[:recording] if entry[:generation] == generation_for(key)
        end

        recording = find_recording(user)
        remember(key, recording)
        recording
      end

      def forget(user_id)
        return if user_id.blank?

        bump!(user_id)
        by_user_id&.delete(user_id)
      end

      def install!
        return if @installed

        RecordingStudio.configuration.hooks.after_record { |event| forget_recorded(event) }
        @installed = true
      end

      private

      def remember(key, recording)
        store = by_user_id || {}
        store[key] = { generation: generation_for(key), recording: recording }
        self.by_user_id = store
      end

      def forget_recorded(event)
        return unless event.respond_to?(:recordable_type)
        return unless event.recordable_type == Profile.name

        recordable = event.recordable
        forget(recordable.user_id) if recordable.respond_to?(:user_id)
      end

      def anonymous?(user)
        user.blank? || !user.respond_to?(:id) || user.id.blank?
      end

      def find_recording(user)
        RecordingStudio::Recording.includes(:recordable).find_by(
          recordable_type: Profile.name,
          recordable_id: Profile.where(user_id: user.id).select(:id),
          trashed_at: nil
        )
      end

      def generation_for(user_id)
        generations[user_id] || 0
      end

      def bump!(user_id)
        generations[user_id] = generation_for(user_id) + 1
      end

      def generations
        Thread.current[:recording_studio_user_profile_memo_generations] ||= {}
      end
    end
  end
end
