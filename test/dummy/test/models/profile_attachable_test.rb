# frozen_string_literal: true

require "digest/md5"
require "test_helper"

class ProfileAttachableTest < ActiveSupport::TestCase
  include ProfileImageTestHelper

  test "Attachable is enabled on Profile only with one-image options" do
    options = RecordingStudio.capability_options(:attachable, for_type: "RecordingStudioUser::Profile")
    types = RecordingStudio.configuration.recordable_types.map(&:to_s)

    assert RecordingStudio.capability_enabled?(:attachable, for: "RecordingStudioUser::Profile")
    refute RecordingStudio.capability_enabled?(:attachable, for: "RecordingStudioUser::People")
    assert_equal [ "image/*" ], options[:allowed_content_types]
    assert_equal %i[image], options[:enabled_attachment_kinds]
    assert_equal 1, options[:max_file_count]
    slots = options[:slots].to_h.deep_symbolize_keys
    assert_equal :one, slots.dig(:avatar, :cardinality)
    assert_equal :one, slots.dig(:background, :cardinality)
    refute_includes RecordingStudio.capability_allowed_parent_types_for("RecordingStudioAttachable::Attachment"),
                    "RecordingStudioUser::People"
    refute_includes types, "RecordingStudioAttachable::Library"
    refute_includes types, "RecordingStudioAttachable::Placement"
    refute RecordingStudio.capability_enabled?(:image_library, for: "RecordingStudioUser::Profile")
    refute RecordingStudio.capability_enabled?(:library_placement, for: "RecordingStudioUser::Profile")
  end

  test "attach_profile_image! records one attachment under the Profile recording" do
    user = RecordingStudioUser.create_user!(
      email: "photo-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Photo",
      last_name: "Owner",
      time_zone: "UTC",
      confirm: true
    )
    profile_recording = RecordingStudioUser.profile_recording_for(user)

    first = attach_profile_photo!(user)
    second = attach_profile_photo!(user, filename: "again.png")

    assert_equal first.id, second.id
    assert_equal profile_recording.id, first.parent_recording_id
    assert_equal "RecordingStudioAttachable::Attachment", first.recordable_type
    assert_equal 1, profile_recording.images.to_a.size
    assert_equal first.id, RecordingStudioUser.profile_image_recording_for(user).id
  end

  test "replace_profile_image! swaps the file on the same attachment recording" do
    user = RecordingStudioUser.create_user!(
      email: "swap-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Swap",
      last_name: "Owner",
      time_zone: "UTC",
      confirm: true
    )
    first = attach_profile_photo!(user)

    File.open(profile_photo_fixture_path, "rb") do |io|
      swapped = RecordingStudioUser.replace_profile_image!(
        user,
        io: io,
        filename: "swapped.png",
        content_type: "image/png",
        actor: user
      )
      assert_equal first.id, swapped.id
    end

    current = RecordingStudioUser.profile_image_recording_for(user)
    assert_equal first.id, current.id
    assert_equal "swapped.png", current.recordable.original_filename
  end

  test "assign_profile_image! attaches then replaces a signed upload, and remove_profile_image! clears it" do
    user = RecordingStudioUser.create_user!(
      email: "signed-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Signed",
      last_name: "Owner",
      time_zone: "UTC",
      confirm: true
    )
    recording = RecordingStudioUser.profile_recording_for(user)
    first = issued_profile_blob!(recording, user, filename: "first.png")
    assigned = RecordingStudioUser.assign_profile_image!(
      user,
      signed_blob_id: RecordingStudioAttachable::DirectUpload.sign(first),
      actor: user
    )

    assert_equal "first.png", assigned.recordable.original_filename
    assert_equal recording.id, assigned.parent_recording_id

    second = issued_profile_blob!(recording, user, filename: "second.png")
    replaced = RecordingStudioUser.assign_profile_image!(
      user,
      signed_blob_id: RecordingStudioAttachable::DirectUpload.sign(second),
      actor: user
    )

    assert_equal assigned.id, replaced.id
    assert_equal "second.png", RecordingStudioUser.profile_image_recording_for(user).recordable.original_filename

    RecordingStudioUser.remove_profile_image!(user, actor: user)

    assert_nil RecordingStudioUser.profile_image_recording_for(user)
  end

  test "People is not attachable" do
    people = File.read(RecordingStudioUser::Engine.root.join("app/models/recording_studio_user/people.rb"))

    refute_includes people, "Capabilities::Attachable"
    refute RecordingStudio.capability_enabled?(:attachable, for: RecordingStudioUser::People)
  end

  test "replace_profile_image! authorizes the actor through Attachable" do
    owner = RecordingStudioUser.create_user!(
      email: "owner-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Owner",
      last_name: "Photo",
      time_zone: "UTC",
      confirm: true
    )
    stranger = RecordingStudioUser.create_user!(
      email: "stranger-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Other",
      last_name: "Person",
      time_zone: "UTC",
      confirm: true
    )
    attach_profile_photo!(owner)

    error = assert_raises(RecordingStudioAttachable::Authorization::NotAuthorizedError) do
      File.open(profile_photo_fixture_path, "rb") do |io|
        RecordingStudioUser.replace_profile_image!(
          owner,
          io: io,
          filename: "stolen.png",
          content_type: "image/png",
          actor: stranger
        )
      end
    end

    assert_match(/Not authorized to upload/, error.message)
    assert_equal "profile.png", RecordingStudioUser.profile_image_recording_for(owner).recordable.original_filename
  end

  test "avatar and background slots attach, replace, and remove independently" do
    user = profile_owner("slots")
    avatar = attach_profile_photo!(user)
    cover = attach_profile_background!(user)

    assert_equal "avatar", avatar.recordable.slot
    assert_equal "background", cover.recordable.slot
    refute_equal avatar.id, cover.id
    assert_equal 2, RecordingStudioUser.profile_recording_for(user).images.to_a.size

    File.open(profile_photo_fixture_path, "rb") do |io|
      swapped_cover = RecordingStudioUser.replace_profile_background_image!(
        user, io: io, filename: "wide.png", content_type: "image/png", actor: user
      )
      assert_equal cover.id, swapped_cover.id
    end

    assert_equal avatar.id, RecordingStudioUser.profile_image_recording_for(user).id
    assert_equal "profile.png", RecordingStudioUser.profile_image_recording_for(user).recordable.original_filename
    assert_equal "wide.png", RecordingStudioUser.profile_background_image_recording_for(user).recordable.original_filename

    File.open(profile_photo_fixture_path, "rb") do |io|
      swapped_avatar = RecordingStudioUser.replace_profile_image!(
        user, io: io, filename: "face.png", content_type: "image/png", actor: user
      )
      assert_equal avatar.id, swapped_avatar.id
    end

    assert_equal cover.id, RecordingStudioUser.profile_background_image_recording_for(user).id
    assert_equal "wide.png", RecordingStudioUser.profile_background_image_recording_for(user).recordable.original_filename
    assert_equal "face.png", RecordingStudioUser.profile_image_recording_for(user).recordable.original_filename

    RecordingStudioUser.remove_profile_background_image!(user, actor: user)

    assert_nil RecordingStudioUser.profile_background_image_recording_for(user)
    assert_equal "face.png", RecordingStudioUser.profile_image_recording_for(user).recordable.original_filename
    assert_equal 1, RecordingStudioUser.profile_recording_for(user).images.to_a.size
  end

  test "a signed background replaces in place and a blob from the other slot is rejected" do
    user = profile_owner("signed-cover")
    recording = RecordingStudioUser.profile_recording_for(user)
    avatar = attach_profile_photo!(user)
    first = issued_profile_blob!(recording, user, filename: "banner.png", slot: "background")
    assigned = RecordingStudioUser.assign_profile_background_image!(
      user, signed_blob_id: RecordingStudioAttachable::DirectUpload.sign(first), actor: user
    )

    assert_equal "background", assigned.recordable.slot
    assert_equal "banner.png", assigned.recordable.original_filename
    assert_equal avatar.id, RecordingStudioUser.profile_image_recording_for(user).id

    second = issued_profile_blob!(recording, user, filename: "banner-two.png", slot: "background")
    replaced = RecordingStudioUser.assign_profile_background_image!(
      user, signed_blob_id: RecordingStudioAttachable::DirectUpload.sign(second), actor: user
    )

    assert_equal assigned.id, replaced.id
    assert_equal "banner-two.png",
                 RecordingStudioUser.profile_background_image_recording_for(user).recordable.original_filename

    crossed = issued_profile_blob!(recording, user, filename: "not-a-cover.png", slot: "avatar")
    assert_raises(ArgumentError) do
      RecordingStudioUser.assign_profile_background_image!(
        user, signed_blob_id: RecordingStudioAttachable::DirectUpload.sign(crossed), actor: user
      )
    end

    assert_equal "banner-two.png",
                 RecordingStudioUser.profile_background_image_recording_for(user).recordable.original_filename
    assert_equal "profile.png", RecordingStudioUser.profile_image_recording_for(user).recordable.original_filename
  end

  test "a legacy avatar with a blank slot still reads, replaces, and removes" do
    user = profile_owner("legacy")
    cover = attach_profile_background!(user)
    image = attach_profile_photo!(user)
    RecordingStudioAttachable::Attachment.where(id: image.recordable_id).update_all(slot: nil)

    found = RecordingStudioUser.profile_image_recording_for(user)
    assert_equal image.id, found.id
    assert_nil found.recordable.slot
    assert_equal cover.id, RecordingStudioUser.profile_background_image_recording_for(user).id

    File.open(profile_photo_fixture_path, "rb") do |io|
      replaced = RecordingStudioUser.replace_profile_image!(
        user, io: io, filename: "fresh.png", content_type: "image/png", actor: user
      )
      assert_equal image.id, replaced.id
    end

    current = RecordingStudioUser.profile_image_recording_for(user)
    assert_equal "avatar", current.recordable.slot
    assert_equal "fresh.png", current.recordable.original_filename
    assert_equal File.binread(profile_photo_fixture_path), current.recordable.file.download
    assert_equal cover.id, RecordingStudioUser.profile_background_image_recording_for(user).id
    assert_equal "cover.png", RecordingStudioUser.profile_background_image_recording_for(user).recordable.original_filename

    RecordingStudioUser.remove_profile_image!(user, actor: user)

    assert_nil RecordingStudioUser.profile_image_recording_for(user)
    assert_equal cover.id, RecordingStudioUser.profile_background_image_recording_for(user).id
  end

  test "replace_profile_background_image! authorizes the actor through Attachable" do
    owner = profile_owner("cover-owner")
    stranger = profile_owner("cover-stranger")
    attach_profile_background!(owner)

    error = assert_raises(RecordingStudioAttachable::Authorization::NotAuthorizedError) do
      File.open(profile_photo_fixture_path, "rb") do |io|
        RecordingStudioUser.replace_profile_background_image!(
          owner, io: io, filename: "stolen.png", content_type: "image/png", actor: stranger
        )
      end
    end

    assert_match(/Not authorized to upload/, error.message)
    assert_equal "cover.png", RecordingStudioUser.profile_background_image_recording_for(owner).recordable.original_filename
  end

  private

  def profile_owner(label)
    RecordingStudioUser.create_user!(
      email: "#{label}-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Photo",
      last_name: "Owner",
      time_zone: "UTC",
      confirm: true
    )
  end

  def issued_profile_blob!(recording, actor, filename:, slot: "avatar")
    bytes = File.binread(profile_photo_fixture_path)
    blob = RecordingStudioAttachable::DirectUpload.prepare!(
      recording: recording,
      actor: actor,
      filename: filename,
      byte_size: bytes.bytesize,
      checksum: Digest::MD5.base64digest(bytes),
      content_type: "image/png",
      slot: slot
    )
    blob.upload(StringIO.new(bytes), identify: false)
    blob
  end
end
