# frozen_string_literal: true

require "test_helper"

class EngineTest < Minitest::Test
  def test_engine_loads_only_english_locale_files
    locale_dir = RecordingStudioUser::Engine.root.join("config/locales")
    loaded = I18n.load_path.select { |path| path.to_s.start_with?(locale_dir.to_s) }

    assert(loaded.any? { |path| path.end_with?("en.yml") })
    refute(loaded.any? { |path| path.end_with?("fr.yml") })
    assert_equal ["en.yml"], Dir.children(locale_dir).sort
  end

  def test_engine_controllers_do_not_hard_code_a_recording_studio_layout
    assert_empty RecordingStudio::Layout.hardcoded_layout_paths(RecordingStudioUser::Engine.root)
  end

  def test_engine_is_isolated_under_recording_studio_user
    assert_predicate RecordingStudioUser::Engine, :isolated?
  end

  def test_engine_defines_profile_sign_in_methods_identities_and_admin_routes
    load File.expand_path("../config/routes.rb", __dir__)

    routes = RecordingStudioUser::Engine.routes.routes.map(&:name).compact

    assert_includes routes, "profile"
    assert_includes routes, "edit_profile"
    assert_includes routes, "sign_in_methods_profile"
    assert_includes routes, "edit_email_profile"
    assert_includes routes, "email_profile"
    assert_includes routes, "verify_email_profile"
    assert_includes routes, "resend_email_profile"
    assert_includes routes, "edit_password_profile"
    assert_includes routes, "password_profile"
    assert_includes routes, "verify_password_profile"
    assert_includes routes, "resend_password_profile"
    assert_includes routes, "new_password_profile"
    assert_includes routes, "profile_identity"
    refute_includes routes, "photo_profile"
    assert_includes routes, "admin"
    refute_includes routes, "admin_user"
    refute_includes routes, "edit_admin_user"
    refute_includes routes, "root"
  end

  def test_profile_show_does_not_render_notice_or_flash
    show = File.read(File.expand_path("../app/views/recording_studio_user/profiles/show.html.erb", __dir__))

    refute_includes show, "notice"
    refute_includes show, "flash"
    refute_includes show, "FlatPack::Alert::Component"
    refute_includes show, "recording_studio_page_nav_right"
    refute_includes show, "recording_access_management_link"
    refute_includes show, "Manage access"
    assert_includes show, 'render "avatar"'
    refute_includes show, 'render "photo"'
    refute_includes show, "file_field_tag"
    refute_includes show, "photo_profile_path"
    refute_includes show, "render_parent_attachment"
    refute_includes show, "render_attachment_image_slot"
    refute_includes show, "render_attachment_file_button"
  end

  def test_profile_authorization_uses_accessible_not_current_user_acl
    controller = File.read(File.expand_path("../app/controllers/recording_studio_user/profiles_controller.rb", __dir__))
    profile = File.read(File.expand_path("../app/models/recording_studio_user/profile.rb", __dir__))
    people = File.read(File.expand_path("../app/models/recording_studio_user/people.rb", __dir__))
    admin = File.read(File.expand_path("../app/controllers/recording_studio_user/admin/users_controller.rb", __dir__))

    assert_includes profile, "RecordingStudio.enable_capability(:accessible, on: self)"
    assert_includes profile, "RecordingStudio::Capabilities::Attachable.to"
    assert_includes profile, 'allowed_content_types: ["image/*"]'
    assert_includes profile, "enabled_attachment_kinds: %i[image]"
    assert_includes profile, "max_file_count: 1"
    assert_includes profile, "avatar: { cardinality: :one }"
    assert_includes profile, "background: { cardinality: :one }"
    refute_includes people, "enable_capability(:accessible"
    refute_includes people, "Capabilities::Attachable"
    assert_includes controller, "RecordingStudioAccessible.authorized?"
    refute_includes controller, "authorize_provider_upload!"
    refute_includes controller, "update_photo"
    refute_includes controller, "photo_return_path"
    refute_includes controller, "can_access?"
    refute_includes controller, "@user.update"
    refute_includes admin, "user.admin?"
  end

  def test_first_owner_uses_bootstrap_on_profile_without_authorizer_swap
    directory = File.read(File.expand_path("../lib/recording_studio_user/directory.rb", __dir__))
    owner = File.read(File.expand_path("../lib/recording_studio_user/profile_owner.rb", __dir__))
    access = File.read(File.expand_path("../lib/recording_studio_user/profile_access.rb", __dir__))

    assert_includes owner, "RecordingStudioAccessible.bootstrap_owner_access!("
    assert_includes owner, "recording: recording"
    assert_includes owner, "actor: user"
    assert_includes access, "RecordingStudioAccessible.grant_access"
    refute_includes directory, "access_management_authorizer"
    refute_includes owner, "access_management_authorizer"
    refute_includes access, "access_management_authorizer"
    refute_includes directory, "AccessCreationContext"
    refute_includes owner, "AccessCreationContext"
    refute_includes access, "AccessCreationContext"
    refute_includes directory, "grant_first_owner"
    refute_includes owner, "grant_first_owner"
    refute_includes access, "first_owner_retry?"
    refute_includes access, "AUTHORIZER_MUTEX"
    refute_includes access, "ensure_owner_access!"
    refute_includes directory, "bootstrap_owner_access!(recording: people_root"
    refute_includes owner, "bootstrap_owner_access!(recording: people_root"
  end

  def test_email_changed_event_name
    assert_equal "email.changed.recording_studio_user", RecordingStudioUser::EmailChanged::EVENT
  end

  def test_password_changed_event_name
    assert_equal "password.changed.recording_studio_user", RecordingStudioUser::PasswordChanged::EVENT
  end

  def test_engine_keeps_public_boot_helpers
    assert_respond_to RecordingStudioUser::Engine, :apply_profiled_user!
    assert_respond_to RecordingStudioUser::Engine, :apply_otp_setup!
    assert_respond_to RecordingStudioUser::Engine, :load_user_class
    assert_equal 0, RecordingStudioUser::Engine.method(:apply_profiled_user!).arity
    assert_equal 1, RecordingStudioUser::Engine.method(:apply_otp_setup!).arity
    assert_equal 0, RecordingStudioUser::Engine.method(:load_user_class).arity
  end

  def test_otp_code_page_keeps_large_monospace_select_all_code
    show = File.read(File.expand_path("../app/views/recording_studio_user/otp_codes/show.html.erb", __dir__))

    assert_includes show, "select-all font-mono text-5xl font-semibold tracking-[0.25em]"
    refute_includes show, "FlatPack::PageTitle::Component"
    refute_includes show, "flat_pack_page_nav"
    refute_includes show, "anchor_href"
    refute_includes show, "recording_studio_user.profile.close"
  end
end
