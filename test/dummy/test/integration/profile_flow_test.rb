# frozen_string_literal: true

require "cgi"
require "digest/md5"
require "test_helper"
require "devise/test/integration_helpers"

class ProfileFlowTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  include ProfileImageTestHelper

  CAMERA_SVG = "M6.827 6.175A2.31 2.31 0 0 1 5.186 7.23"

  setup do
    @user = RecordingStudioUser.create_user!(
      email: "profile-flow-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Profile",
      last_name: "User",
      time_zone: "UTC",
      confirm: true
    )
    accept_pending_live_terms!(@user)
  end

  test "profiles require the existing Devise sign-in flow" do
    get recording_studio_users.profile_path

    assert_redirected_to new_user_session_path
  end

  test "profile routes do not accept a user id" do
    other = RecordingStudioUser.create_user!(
      email: "other-profile-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Other",
      last_name: "User",
      time_zone: "UTC",
      confirm: true
    )

    sign_in @user

    get "#{recording_studio_users.profile_path}/#{other.id}"

    assert_response :not_found
  end

  test "the host does not expose unscoped profile helpers" do
    named_routes = Rails.application.routes.named_routes.names

    refute_includes named_routes, :profile
    refute_includes named_routes, :edit_profile
    assert_includes named_routes, :recording_studio_users
  end

  test "signup helper records a Profile and display_name reads it" do
    assert_equal "Profile User", @user.display_name
    assert_equal "Profile", RecordingStudioUser.profile_for(@user).first_name
    refute @user.has_attribute?(:first_name)
  end

  test "profile chrome has no close link and keeps Back on edit and sign-in methods" do
    sign_in @user
    profile = recording_studio_users.profile_path

    get profile

    assert_response :success
    assert_select "nav.flat-pack-page-nav", count: 1
    assert_select %(nav.flat-pack-page-nav button[aria-label="Go back"]), count: 1
    assert_select "[aria-label=Close]", count: 0
    assert_select %(a[href="#{recording_studio_users.edit_profile_path}"]), text: "Edit"

    get recording_studio_users.edit_profile_path

    assert_response :success
    assert_profile_back_link(profile)
    assert_select "[aria-label=Close]", count: 0

    get recording_studio_users.sign_in_methods_profile_path

    assert_response :success
    assert_profile_back_link(profile)
    assert_select "[aria-label=Close]", count: 0
  end

  test "signed-in owners can show and edit their Accessible Profile" do
    sign_in @user

    get recording_studio_users.profile_path

    assert_response :success
    assert_includes response.body, "Profile User"
    assert_includes response.body, "UTC"
    refute_includes response.body, "can_access?"

    get recording_studio_users.edit_profile_path

    assert_response :success
    assert_includes response.body, "Profile"
    assert_includes response.body, "User"
  end

  test "profile update revises the Profile snapshot instead of User columns" do
    sign_in @user
    recording = RecordingStudioUser.profile_recording_for(@user)
    original_profile_id = RecordingStudioUser.profile_for(@user).id

    patch recording_studio_users.profile_path, params: {
      user: { first_name: "Revised", last_name: "Name", time_zone: "Eastern Time (US & Canada)" }
    }

    assert_redirected_to recording_studio_users.profile_path
    follow_redirect!
    assert_response :success
    assert_includes Nokogiri::HTML(response.body).text, "Revised Name"
    assert_includes Nokogiri::HTML(response.body).text, "Eastern Time (US & Canada)"
    assert_equal recording.id, RecordingStudioUser.profile_recording_for(@user).id
    refute_equal original_profile_id, RecordingStudioUser.profile_for(@user).id
    refute @user.reload.has_attribute?(:first_name)
  end

  test "profile update assigns a signed photo and can clear it" do
    sign_in @user
    recording = RecordingStudioUser.profile_recording_for(@user)
    bytes = File.binread(profile_photo_fixture_path)
    blob = RecordingStudioAttachable::DirectUpload.prepare!(
      recording: recording,
      actor: @user,
      filename: "from-form.png",
      byte_size: bytes.bytesize,
      checksum: Digest::MD5.base64digest(bytes),
      content_type: "image/png",
      slot: "avatar"
    )
    blob.upload(StringIO.new(bytes), identify: false)

    patch recording_studio_users.profile_path, params: {
      user: { first_name: "Profile", last_name: "User", time_zone: "UTC" },
      profile_image: { signed_blob_id: RecordingStudioAttachable::DirectUpload.sign(blob) }
    }

    assert_redirected_to recording_studio_users.profile_path
    image = RecordingStudioUser.profile_image_recording_for(@user)
    assert_equal "from-form.png", image.recordable.original_filename

    patch recording_studio_users.profile_path, params: {
      user: { first_name: "Profile", last_name: "User", time_zone: "UTC" },
      profile_image: { remove: "1" }
    }

    assert_redirected_to recording_studio_users.profile_path
    assert_nil RecordingStudioUser.profile_image_recording_for(@user)
  end

  test "html form upload keeps the avatar on the revised profile after reload" do
    sign_in @user
    recording = RecordingStudioUser.profile_recording_for(@user)
    original_profile_id = recording.recordable_id
    fixture = File.binread(profile_photo_fixture_path)

    get recording_studio_users.edit_profile_path

    assert_response :success
    assert_select %(form[method="post"][enctype="multipart/form-data"])

    patch recording_studio_users.profile_path, params: {
      user: { first_name: "Revised", last_name: "User", time_zone: "UTC" },
      profile_image: {
        file: Rack::Test::UploadedFile.new(profile_photo_fixture_path, "image/png"),
        signed_blob_id: "",
        remove: "0"
      }
    }

    assert_redirected_to recording_studio_users.profile_path
    image = RecordingStudioUser.profile_image_recording_for(@user)
    current = RecordingStudioUser.profile_for(@user)

    assert_equal "profile.png", image.recordable.original_filename
    assert_equal recording.id, image.parent_recording_id
    assert_equal current.id, image.parent_recording.recordable_id
    refute_equal original_profile_id, current.id
    assert_equal fixture, image.recordable.file.download

    follow_redirect!

    assert_response :success
    assert_includes response.body, "Revised User"
    assert_avatar_visible!(image)

    get recording_studio_users.profile_path

    assert_response :success
    assert_avatar_visible!(image)

    patch recording_studio_users.profile_path, params: {
      user: { first_name: "Again", last_name: "User", time_zone: "UTC" },
      profile_image: { file: "", signed_blob_id: "", remove: "0" }
    }

    assert_redirected_to recording_studio_users.profile_path
    kept = RecordingStudioUser.profile_image_recording_for(@user)
    assert_equal image.id, kept.id
    assert_equal "Again", RecordingStudioUser.profile_for(@user).first_name
    assert_equal fixture, kept.recordable.file.download
  end

  test "a rejected profile image shows an error and does not attach" do
    sign_in @user
    notes = nil
    notes = Tempfile.new([ "notes", ".txt" ])
    notes.write("not an image")
    notes.close

    patch recording_studio_users.profile_path, params: {
      user: { first_name: "Profile", last_name: "User", time_zone: "UTC" },
      profile_image: { file: Rack::Test::UploadedFile.new(notes.path, "text/plain") }
    }

    assert_response :unprocessable_entity
    assert_nil RecordingStudioUser.profile_image_recording_for(@user)
    assert_match(/not allowed/i, response.body)
  ensure
    notes&.close!
  end

  test "an oversized profile image shows an error and does not attach" do
    original_limit = RecordingStudioAttachable.configuration.max_file_size
    RecordingStudioAttachable.configuration.max_file_size = 1
    sign_in @user

    patch recording_studio_users.profile_path, params: {
      user: { first_name: "Profile", last_name: "User", time_zone: "UTC" },
      profile_image: { file: Rack::Test::UploadedFile.new(profile_photo_fixture_path, "image/png") }
    }

    assert_response :unprocessable_entity
    assert_nil RecordingStudioUser.profile_image_recording_for(@user)
    assert_match(/maximum file size/i, response.body)
  ensure
    RecordingStudioAttachable.configuration.max_file_size = original_limit
  end

  test "signed-in users without an Accessible grant are forbidden" do
    locked_out = User.new(
      email: "locked-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    locked_out.skip_confirmation!
    locked_out.save!
    RecordingStudioUser.people_root.record(RecordingStudioUser::Profile) do |profile|
      profile.user_id = locked_out.id
      profile.first_name = "Locked"
      profile.last_name = "Out"
      profile.time_zone = "UTC"
    end

    sign_in locked_out
    get recording_studio_users.profile_path

    assert_response :forbidden
  end

  test "profile show does not render notice or flash itself" do
    show = File.read(RecordingStudioUser::Engine.root.join("app/views/recording_studio_user/profiles/show.html.erb"))

    refute_includes show, "notice"
    refute_includes show, "flash"
    refute_includes show, "FlatPack::Alert::Component"
  end

  test "profile show uses default layout chrome with one flash and an empty access slot" do
    recording = RecordingStudioUser.profile_recording_for(@user)

    get recording_studio_users.profile_path
    assert_redirected_to new_user_session_path

    post user_session_path, params: {
      user: { email: @user.email, password: "Password123!" }
    }
    follow_redirect!
    get recording_studio_users.profile_path

    assert_response :success
    assert_equal recording_studio_users.profile_path, path
    assert_select %(body[data-recording-studio-default-layout="true"]), count: 1
    assert_select %(html[data-theme="rounded"]), count: 1
    assert_select %(a[href="#{recording_studio_accessible.recording_accesses_path(recording)}"]), count: 0
    refute_includes response.body, "Manage access"
    refute_includes response.body, "Sign out"
    refute_includes response.body, "Root Switchable"
    refute_includes response.body, "flat-pack-sidebar-layout"
    refute_includes response.body, "Add a photo"
    refute_includes response.body, "Swap this photo"
    refute_includes response.body, "Add photo"
    refute_includes response.body, "Replace photo"
    refute_includes response.body, "Your name, email, and photo."
    refute_includes response.body, "Just you."
    assert_select "h1", text: "My Profile", count: 1
    assert_select "header a", text: "Edit"
    assert_includes response.body, "shadow-[var(--shadow-md)]"
    assert_equal 1, response.body.scan("md:grid-cols-2").size
    refute_includes response.body, "inline-flex flex-wrap items-center"
    assert_select "dt", count: 0
    assert_includes response.body, "Profile User"
    assert_includes response.body, @user.email
    assert_includes response.body, "UTC"
    refute_includes response.body, "parent-attachment-slot"
    refute_includes response.body, "attachment-chrome-image_slot"
    assert_select "turbo-frame#profile-photo", count: 0
    refute_includes response.body, CAMERA_SVG
    assert_select "input[type='file']", count: 0
    refute_includes response.body, "Choose File"
    refute_includes response.body, recording_studio_attachable.recording_attachment_upload_path(recording)
    refute_includes response.body, recording_studio_attachable.recording_attachment_imports_path(recording)
    refute_includes response.body, 'name="attachment[name]"'
    refute_includes response.body, 'name="attachment[description]"'
    assert_includes response.body, "M12 2C6.48 2 2 6.48"
    refute File.exist?(Rails.root.join("app/views/layouts/recording_studio/default_layout.html.erb"))
  end

  test "profile edit uses the same default layout chrome" do
    sign_in @user
    recording = RecordingStudioUser.profile_recording_for(@user)

    get recording_studio_users.edit_profile_path

    assert_response :success
    assert_select %(body[data-recording-studio-default-layout="true"]), count: 1
    assert_select %(html[data-theme="rounded"]), count: 1
    assert_select %(a[href="#{recording_studio_accessible.recording_accesses_path(recording)}"]), count: 0
    refute_includes response.body, "Manage access"
    refute_includes response.body, "Sign out"
    refute_includes response.body, "Root Switchable"
    refute_includes response.body, "flat-pack-sidebar-layout"
    refute_includes response.body, "Add a photo"
    refute_includes response.body, "Swap this photo"
    refute_includes response.body, "Choose File"
    assert_includes response.body, "Change your name, a short bio, email, time zone, language, photo, or cover."
    assert_includes response.body, "user_locale"
    assert_includes response.body, "Language"
    assert_includes response.body, "Default English"
    assert_includes response.body, "English"
    assert_includes response.body, "Français"
    refute_includes response.body, "日本語"
    refute_includes response.body, "Tidy up"
    refute_includes response.body, "The photo lives here too."
    assert_equal 1, response.body.scan("md:grid-cols-2").size
    assert_includes response.body, "user_first_name"
    assert_includes response.body, "user_last_name"
    assert_includes response.body, "user_description"
    assert_includes response.body, "About you"
    assert_select %(textarea[name="user[description]"][rows="4"][maxlength="500"])
    refute_includes response.body, "[&>*]:rounded-none"
    refute_includes response.body, "[&>*:first-child]:rounded-l-md"
    assert_includes response.body, "Update profile"
    assert_includes response.body, "Cancel"
    assert_includes response.body, "pt-4"
    assert_select "#profile-photo"
    assert_select %(form[data-controller="recording-studio-attachable--attachment-revision-upload"])
    assert_select %(input[type="file"][name="profile_image[file]"][accept="image/*"])
    assert_select %[div[data-controller="flat-pack--image-input"]]
    refute_includes response.body, ">Add<"
    refute_includes response.body, "parent-attachment-slot"
    refute_includes response.body, "attachment-chrome-image_slot"
    refute_includes response.body, "render_attachment_image_slot"
    assert_includes response.body, CAMERA_SVG
    assert_includes response.body, "h-24 w-24"
    assert_includes response.body, "mb-8"
    assert_includes unescaped_page, recording_studio_attachable.recording_direct_uploads_path(recording)
    refute_includes response.body, recording_studio_attachable.recording_attachment_imports_path(recording)
    refute_match(%r{href="#{Regexp.escape(recording_studio_attachable.recording_attachments_path(recording))}"}, response.body)
    refute_includes response.body, 'name="attachment[name]"'
    refute_includes response.body, 'name="attachment[description]"'
  end

  test "profile show and edit display one attached image and a replace path" do
    sign_in @user
    recording = RecordingStudioUser.profile_recording_for(@user)
    image = attach_profile_photo!(@user)

    get recording_studio_users.profile_path

    assert_response :success
    refute_includes response.body, "Swap this photo"
    refute_includes response.body, "Add a photo"
    refute_includes response.body, "parent-attachment-slot"
    refute_includes response.body, "attachment-chrome-image_slot"
    assert_select "turbo-frame#profile-photo", count: 0
    refute_includes response.body, CAMERA_SVG
    assert_select "input[type='file']", count: 0
    refute_match(%r{href="#{Regexp.escape(recording_studio_attachable.attachment_path(image))}"}, response.body)
    assert(
      response.body.include?(recording_studio_attachable.attachment_preview_file_path(image, variant_name: :square_med)) ||
        response.body.include?(recording_studio_attachable.attachment_file_path(image))
    )
    refute_includes response.body, recording_studio_attachable.recording_attachments_path(recording)
    refute_includes response.body, "Manage access"
    refute_includes response.body, 'name="attachment[name]"'
    refute_includes response.body, 'name="attachment[description]"'

    get recording_studio_users.edit_profile_path

    assert_response :success
    refute_includes response.body, "Swap this photo"
    refute_includes response.body, "Choose File"
    assert_includes response.body, "profile-photo"
    assert_select "#profile-photo"
    assert_select %(input[type="file"][name="profile_image[file]"])
    assert_select %(input[type="hidden"][name="profile_image[remove]"][value="0"])
    assert_select %[div[data-controller="flat-pack--image-input"]]
    refute_includes response.body, ">Change<"
    assert_select %(a[href="#{recording_studio_users.edit_email_profile_path}"]), text: "Change email"
    refute_includes response.body, "parent-attachment-slot"
    refute_includes response.body, "attachment-chrome-image_slot"
    assert_includes response.body, "h-24 w-24"
    refute_match(%r{href="#{Regexp.escape(recording_studio_attachable.attachment_path(image))}"}, response.body)
    assert_includes unescaped_page, recording_studio_attachable.recording_direct_uploads_path(recording)
    refute_includes response.body, "Manage access"
    refute_includes response.body, 'name="attachment[name]"'
    refute_includes response.body, 'name="attachment[description]"'
  end

  test "camera posts persist through attachable and stay on edit profile" do
    sign_in @user
    recording = RecordingStudioUser.profile_recording_for(@user)
    edit_path = recording_studio_users.edit_profile_path

    assert_difference -> { RecordingStudioUser.profile_recording_for(@user).images.to_a.size }, +1 do
      post recording_studio_attachable.recording_attachment_imports_path(
        recording,
        redirect_mode: "return_to",
        return_to: edit_path,
        slot: "avatar"
      ), params: {
        attachment_import: {
          attachments: [
            { file: Rack::Test::UploadedFile.new(profile_photo_fixture_path, "image/png") }
          ]
        }
      }
    end

    assert_redirected_to edit_path
    first = RecordingStudioUser.profile_image_recording_for(@user)
    assert_equal "profile.png", first.recordable.original_filename

    bytes = File.binread(profile_photo_fixture_path)
    blob = RecordingStudioAttachable::DirectUpload.prepare!(
      recording: recording,
      actor: @user,
      filename: "swapped.png",
      byte_size: bytes.bytesize,
      checksum: Digest::MD5.base64digest(bytes),
      content_type: "image/png",
      slot: "avatar"
    )
    blob.upload(StringIO.new(bytes), identify: false)

    patch recording_studio_attachable.attachment_path(
      first,
      redirect_mode: "return_to",
      return_to: edit_path,
      slot: "avatar"
    ), params: {
      attachment: { signed_blob_id: RecordingStudioAttachable::DirectUpload.sign(blob) }
    }

    assert_redirected_to edit_path
    follow_redirect!
    assert_response :success
    assert_includes response.body, "profile-photo"
    refute_includes response.body, "parent-attachment-slot"
    refute_includes response.body, 'name="attachment[name]"'
    refute_includes response.body, 'name="attachment[description]"'
    refute_match(%r{href="#{Regexp.escape(recording_studio_attachable.attachment_path(first))}"}, response.body)
    assert_equal 1, RecordingStudioUser.profile_recording_for(@user).images.to_a.size
    assert_equal first.id, RecordingStudioUser.profile_image_recording_for(@user).id
    assert_equal "swapped.png", RecordingStudioUser.profile_image_recording_for(@user).recordable.original_filename
  end

  test "profile photo replace uses one core PageNav and rounded default layout" do
    sign_in @user
    recording = RecordingStudioUser.profile_recording_for(@user)
    image = attach_profile_photo!(@user)
    override = Rails.root.join("app/views/recording_studio_attachable/attachments/show.html.erb")

    get recording_studio_attachable.attachment_path(
      image,
      redirect_mode: "return_to",
      return_to: recording_studio_users.profile_path
    )

    assert_response :success
    assert File.exist?(override)
    refute_includes File.read(override), "FlatPack::PageNav"
    refute File.exist?(Rails.root.join("app/views/layouts/recording_studio/default_layout.html.erb"))
    assert_select %(body[data-recording-studio-default-layout="true"]), count: 1
    assert_select %(html[data-theme="rounded"]), count: 1
    assert_select "nav.flat-pack-page-nav", count: 1
    assert_select %(nav.flat-pack-page-nav a[aria-label="Back"]), count: 1
    assert_select %(a[href="#{recording_studio_accessible.recording_accesses_path(recording)}"]), count: 0
    refute_includes response.body, "Manage access"
    refute_includes response.body, "Sign out"
    refute_includes response.body, "Root Switchable"
    refute_includes response.body, "flat-pack-sidebar-layout"
    assert_includes response.body, "Save"
    assert_includes response.body, "Name"
    assert_includes response.body, image.recordable.original_filename
  end

  test "profile description saves, shows with line breaks escaped, and clears" do
    sign_in @user
    bio = "Line one\nLine two & <script>alert(1)</script>"

    patch recording_studio_users.profile_path, params: {
      user: {
        first_name: "Profile",
        last_name: "User",
        time_zone: "UTC",
        description: bio
      }
    }

    assert_redirected_to recording_studio_users.profile_path
    profile = RecordingStudioUser.profile_for(@user)
    assert_equal bio, profile.description

    follow_redirect!
    assert_response :success
    assert_includes response.body, "<p>Line one\n<br />Line two &amp; alert(1)</p>"
    rendered_bio = Nokogiri::HTML(response.body).at_css("div.fp-text")
    assert rendered_bio
    assert_equal 0, rendered_bio.css("script").size

    patch recording_studio_users.profile_path, params: {
      user: {
        first_name: "Profile",
        last_name: "User",
        time_zone: "UTC"
      }
    }

    assert_redirected_to recording_studio_users.profile_path
    assert_equal bio, RecordingStudioUser.profile_for(@user).description

    patch recording_studio_users.profile_path, params: {
      user: {
        first_name: "Profile",
        last_name: "User",
        time_zone: "UTC",
        description: "   "
      }
    }

    assert_redirected_to recording_studio_users.profile_path
    assert_nil RecordingStudioUser.profile_for(@user).description

    follow_redirect!
    assert_response :success
    refute_includes response.body, "Line one"
    assert_nil Nokogiri::HTML(response.body).at_css("div.fp-text")
  end

  test "profile update rejects a description longer than 500 characters" do
    sign_in @user

    patch recording_studio_users.profile_path, params: {
      user: {
        first_name: "Profile",
        last_name: "User",
        time_zone: "UTC",
        description: "a" * 501
      }
    }

    assert_response :unprocessable_entity
    assert_nil RecordingStudioUser.profile_for(@user).description
    assert_match(/too long/i, response.body)
  end

  test "edit profile persists preferred language in extras and blank unsets it" do
    sign_in @user

    get recording_studio_users.edit_profile_path
    assert_response :success
    assert_includes response.body, 'id="user_locale"'

    patch recording_studio_users.profile_path, params: {
      user: {
        first_name: "Profile",
        last_name: "User",
        time_zone: "UTC",
        locale: "fr"
      }
    }

    assert_redirected_to recording_studio_users.profile_path
    profile = RecordingStudioUser.profile_for(@user)
    assert_equal "fr", profile.locale
    assert_equal({ "locale" => "fr" }, profile.additional_profile_attributes)

    follow_redirect!
    assert_response :success
    assert_includes Nokogiri::HTML(response.body).text, "Français"

    patch recording_studio_users.profile_path, params: {
      user: {
        first_name: "Profile",
        last_name: "User",
        time_zone: "UTC",
        locale: ""
      }
    }

    assert_redirected_to recording_studio_users.profile_path
    profile = RecordingStudioUser.profile_for(@user)
    assert_nil profile.locale
    assert_equal({}, profile.additional_profile_attributes)
  end

  test "language field is hidden when locale is not allowlisted" do
    original = RecordingStudioUser.config.additional_profile_attributes
    RecordingStudioUser.config.additional_profile_attributes = []
    sign_in @user

    get recording_studio_users.edit_profile_path

    assert_response :success
    refute_includes response.body, "user_locale"
    refute_includes response.body, "Change your name, a short bio, email, time zone, language, photo, or cover."
    assert_includes response.body, "Change your name, a short bio, email, time zone, photo, or cover."
  ensure
    RecordingStudioUser.config.additional_profile_attributes = original
  end

  test "a current_user-only ACL is not used for profile authorization" do
    controller = File.read(RecordingStudioUser::Engine.root.join("app/controllers/recording_studio_user/profiles_controller.rb"))

    assert_includes controller, "RecordingStudioAccessible.authorized?"
    assert_includes controller, "authorize_profile_access!"
    refute_includes controller, "authorize_provider_upload!"
    refute_includes controller, "can_access?"
    refute_includes controller, "@user.update"
    refute_includes controller, "current_user.admin"
    refute_includes controller, "user.admin?"
  end

  test "profile show centers the avatar on a fallback cover when no background is set" do
    sign_in @user
    attach_profile_photo!(@user)

    get recording_studio_users.profile_path

    assert_response :success
    assert_select ".fp-card--body-center", count: 1
    assert_select ".fp-cover__banner", count: 1
    assert_select "img.fp-cover__image", count: 0
    assert_cover_ring_is_circular
    assert_select ".fp-text", text: /#{Regexp.escape(@user.email)}/
    assert_includes response.body, "Profile User"
    assert_includes response.body, "UTC"
  end

  test "profile show uses the uploaded background as the cover" do
    sign_in @user
    avatar = attach_profile_photo!(@user)
    cover = attach_profile_background!(@user)

    get recording_studio_users.profile_path

    assert_response :success
    assert_select ".fp-card--body-center", count: 1
    assert_select "img.fp-cover__image", count: 1
    assert_cover_ring_is_circular
    assert_select ".fp-text", text: /#{Regexp.escape(@user.email)}/
    assert_includes response.body, recording_studio_attachable.attachment_file_path(cover)
    assert_avatar_visible!(avatar)
    assert_includes response.body, "Profile User"
  end

  test "profile edit offers a circular photo and a wide cover" do
    sign_in @user

    get recording_studio_users.edit_profile_path

    assert_response :success
    assert_select "#profile-photo"
    assert_select "#profile-background"
    assert_select %(input[type="file"][name="profile_image[file]"][accept="image/*"])
    assert_select %(input[type="file"][name="profile_background_image[file]"][accept="image/*"])
    assert_includes response.body, "Photo"
    assert_includes response.body, "Cover"
    assert_includes response.body, "A wide picture behind your photo."
    assert_includes response.body, "h-24 w-24"
    assert_includes response.body, "h-20 w-36"
    assert_select %(form[data-controller="recording-studio-attachable--attachment-revision-upload"])
    assert_select %(#profile-background[data-controller="recording-studio-attachable--attachment-revision-upload"])
    assert_includes unescaped_page, "slot=background"
  end

  test "the owner can upload, replace, and remove a cover without touching the avatar" do
    sign_in @user
    avatar = attach_profile_photo!(@user)

    patch recording_studio_users.profile_path, params: profile_fields.merge(
      profile_background_image: {
        file: Rack::Test::UploadedFile.new(profile_photo_fixture_path, "image/png"),
        signed_blob_id: "",
        remove: "0"
      }
    )

    assert_redirected_to recording_studio_users.profile_path
    cover = RecordingStudioUser.profile_background_image_recording_for(@user)
    assert_equal "background", cover.recordable.slot
    assert_equal "profile.png", cover.recordable.original_filename
    assert_equal avatar.id, RecordingStudioUser.profile_image_recording_for(@user).id

    patch recording_studio_users.profile_path, params: profile_fields.merge(
      profile_background_image: {
        file: Rack::Test::UploadedFile.new(profile_photo_fixture_path, "image/png", original_filename: "next.png"),
        signed_blob_id: "",
        remove: "0"
      }
    )

    assert_redirected_to recording_studio_users.profile_path
    replaced = RecordingStudioUser.profile_background_image_recording_for(@user)
    assert_equal cover.id, replaced.id
    assert_equal "next.png", replaced.recordable.original_filename
    assert_equal "profile.png", RecordingStudioUser.profile_image_recording_for(@user).recordable.original_filename

    patch recording_studio_users.profile_path, params: profile_fields.merge(
      profile_background_image: { remove: "1" }
    )

    assert_redirected_to recording_studio_users.profile_path
    assert_nil RecordingStudioUser.profile_background_image_recording_for(@user)
    assert_equal avatar.id, RecordingStudioUser.profile_image_recording_for(@user).id
  end

  test "cover uploads fail closed for a signed-out visitor and a profile without a grant" do
    patch recording_studio_users.profile_path, params: profile_fields.merge(
      profile_background_image: {
        file: Rack::Test::UploadedFile.new(profile_photo_fixture_path, "image/png")
      }
    )

    assert_redirected_to new_user_session_path
    assert_nil RecordingStudioUser.profile_background_image_recording_for(@user)

    locked_out = User.new(
      email: "locked-cover-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    locked_out.skip_confirmation!
    locked_out.save!
    RecordingStudioUser.people_root.record(RecordingStudioUser::Profile) do |profile|
      profile.user_id = locked_out.id
      profile.first_name = "Locked"
      profile.last_name = "Out"
      profile.time_zone = "UTC"
    end

    sign_in locked_out

    patch recording_studio_users.profile_path, params: profile_fields.merge(
      profile_background_image: {
        file: Rack::Test::UploadedFile.new(profile_photo_fixture_path, "image/png")
      }
    )

    assert_response :forbidden
    assert_nil RecordingStudioUser.profile_background_image_recording_for(locked_out)
    assert_nil RecordingStudioUser.profile_background_image_recording_for(@user)
  end

  test "another signed-in member cannot write this profile's cover" do
    sign_in @user
    attach_profile_background!(@user)
    sign_out @user

    other = RecordingStudioUser.create_user!(
      email: "other-cover-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Other",
      last_name: "Member",
      time_zone: "UTC",
      confirm: true
    )
    accept_pending_live_terms!(other)
    sign_in other

    patch recording_studio_users.profile_path, params: profile_fields.merge(
      profile_background_image: { remove: "1" }
    )

    assert_redirected_to recording_studio_users.profile_path
    assert_equal "cover.png", RecordingStudioUser.profile_background_image_recording_for(@user).recordable.original_filename
    assert_nil RecordingStudioUser.profile_background_image_recording_for(other)
  end

  test "profile phone saves, stays the same on resubmit, and hides until the switch is on" do
    sign_in @user

    get recording_studio_users.edit_profile_path
    assert_response :success
    filtered = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
    assert_equal "[FILTERED]", filtered.filter(phone_number: "+61412345678").fetch(:phone_number)
    assert_select %(input[type="hidden"][name="user[phone_country]"])
    assert_select %(input[type="tel"][name="user[phone_number]"][id="user_phone_number"][autocomplete="tel-national"])
    assert_select %(input[type="hidden"][name="user[show_phone_number]"][value="0"])
    assert_select %(input[type="checkbox"][name="user[show_phone_number]"][value="1"])
    assert_includes response.body, "Show my phone number on my profile"

    patch recording_studio_users.profile_path, params: profile_fields.deep_merge(
      user: { phone_country: "AU", phone_number: "0412 345 678", show_phone_number: "0" }
    )
    assert_redirected_to recording_studio_users.profile_path
    profile = RecordingStudioUser.profile_for(@user)
    assert_equal "+61412345678", profile.phone_number
    assert_equal "AU", profile.phone_country
    refute profile.show_phone_number?
    assert_nil RecordingStudioUser.public_phone_for(@user)

    follow_redirect!
    assert_select "#profile-phone", text: /\+61412345678/
    assert_select "#profile-phone", text: /Hidden/

    get recording_studio_users.edit_profile_path
    assert_equal "412345678", css_select(%(input[name="user[phone_number]"])).first["value"]
    assert_equal "AU", css_select(%(input[name="user[phone_country]"])).first["value"]

    patch recording_studio_users.profile_path, params: profile_fields.deep_merge(
      user: {
        phone_country: "AU",
        phone_number: "412345678",
        show_phone_number: "1"
      }
    )
    assert_redirected_to recording_studio_users.profile_path
    profile = RecordingStudioUser.profile_for(@user)
    assert_equal "+61412345678", profile.phone_number
    assert profile.show_phone_number?
    assert_equal "+61412345678", RecordingStudioUser.public_phone_for(profile)

    follow_redirect!
    assert_select "#profile-phone", text: /\+61412345678/
    assert_select "#profile-phone", text: /Hidden/, count: 0
  end

  test "profile phone rejects an invalid number and a blank number clears it" do
    sign_in @user

    patch recording_studio_users.profile_path, params: profile_fields.deep_merge(
      user: { phone_country: "US", phone_number: "+61412345678", show_phone_number: "1" }
    )
    assert_response :unprocessable_entity
    assert_includes response.body, "is not a valid phone number"
    assert_nil RecordingStudioUser.profile_for(@user).phone_number

    patch recording_studio_users.profile_path, params: profile_fields.deep_merge(
      user: { phone_country: "AU", phone_number: "+61 412 345 678", show_phone_number: "1" }
    )
    assert_redirected_to recording_studio_users.profile_path
    assert_equal "+61412345678", RecordingStudioUser.profile_for(@user).phone_number

    patch recording_studio_users.profile_path, params: profile_fields.deep_merge(
      user: { phone_country: "AU", phone_number: "", show_phone_number: "1" }
    )
    assert_redirected_to recording_studio_users.profile_path
    cleared = RecordingStudioUser.profile_for(@user)
    assert_nil cleared.phone_number
    assert_nil cleared.phone_country
    assert cleared.show_phone_number?

    get recording_studio_users.profile_path
    assert_select "#profile-phone", count: 0
  end

  test "profile phone stays off the edit and show screens when the feature is disabled" do
    previous = RecordingStudioUser.config.profile_phone_enabled
    sign_in @user
    patch recording_studio_users.profile_path, params: profile_fields.deep_merge(
      user: { phone_country: "AU", phone_number: "0412345678", show_phone_number: "1" }
    )
    assert_equal "+61412345678", RecordingStudioUser.profile_for(@user).phone_number

    RecordingStudioUser.config.profile_phone_enabled = false

    get recording_studio_users.edit_profile_path
    assert_response :success
    assert_select %(input[name="user[phone_number]"]), count: 0
    assert_select %(input[name="user[show_phone_number]"]), count: 0

    get recording_studio_users.profile_path
    assert_select "#profile-phone", count: 0
    refute_includes response.body, "+61412345678"

    patch recording_studio_users.profile_path, params: profile_fields.deep_merge(
      user: { phone_country: "US", phone_number: "(415) 555-2671", show_phone_number: "0" }
    )
    assert_redirected_to recording_studio_users.profile_path
    kept = RecordingStudioUser.profile_for(@user)
    assert_equal "+61412345678", kept.phone_number
    assert_equal "AU", kept.phone_country
    assert kept.show_phone_number?
    assert_nil RecordingStudioUser.public_phone_for(@user)
  ensure
    RecordingStudioUser.config.profile_phone_enabled = previous
  end

  private

  def profile_fields
    { user: { first_name: "Profile", last_name: "User", time_zone: "UTC" } }
  end

  def unescaped_page
    CGI.unescapeHTML(response.body)
  end

  def assert_profile_back_link(profile)
    assert_select %(nav.flat-pack-page-nav a[aria-label="My Profile"][href="#{profile}"]), count: 1
  end

  def assert_cover_ring_is_circular
    child = css_select(".fp-cover__ring > *").first

    assert child
    assert_equal "span", child.name
    assert_includes child["class"], "rounded-[var(--avatar-radius-circle)]"
    assert_select ".fp-cover__ring [data-controller=?]", "flat-pack--tooltip", count: 0
  end

  def assert_avatar_visible!(image)
    preview = recording_studio_attachable.attachment_preview_file_path(image, variant_name: :square_med)
    original = recording_studio_attachable.attachment_file_path(image)

    assert response.body.include?(preview) || response.body.include?(original)
  end
end
