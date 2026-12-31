# frozen_string_literal: true

require "test_helper"

class RecordingStudioUserTest < Minitest::Test
  def test_version_and_engine_exist
    assert_equal "0.60.0", RecordingStudioUser::VERSION
    assert_equal "recording_studio_user/code_sign_in", RecordingStudioUser::CodeSignInToken::PURPOSE
    assert_operator RecordingStudioUser::Services::OpenCodeSignIn, :<, RecordingStudio::Services::BaseService
    assert_kind_of Class, RecordingStudioUser::Engine
    RecordingStudioUser::Engine.load_view_helpers!
    assert defined?(RecordingStudioUser::OmniauthHelper)
    assert defined?(RecordingStudioUser::ImpersonationHelper)
  end

  def test_omniauth_views_use_flatpack_without_restyling_profile_edit
    continue_partial = File.read(
      File.expand_path("../app/views/recording_studio_user/omniauth/_continue_with_providers.html.erb", __dir__)
    )
    sign_in_methods = File.read(
      File.expand_path("../app/views/recording_studio_user/sign_in_methods/show.html.erb", __dir__)
    )
    profile_show = File.read(
      File.expand_path("../app/views/recording_studio_user/profiles/show.html.erb", __dir__)
    )
    profile_edit = File.read(
      File.expand_path("../app/views/recording_studio_user/profiles/edit.html.erb", __dir__)
    )

    assert_includes continue_partial, "recording_studio_user_omniauth_provider_names"
    assert_includes continue_partial, "recording_studio_user.omniauth.continue_with"
    assert_includes continue_partial, "form_with"
    assert_includes continue_partial, "FlatPack::Button::Component"
    assert_includes continue_partial, "icon: button_icon"
    refute_includes continue_partial, 't("recording_studio_user.omniauth.or")'
    chooser = File.read(
      File.expand_path("../app/views/recording_studio_user/auth/_provider_chooser.html.erb", __dir__)
    )
    refute_includes chooser, 't("recording_studio_user.omniauth.or")'
    assert_includes chooser, "recording_studio_user.auth.continue_with_email"
    refute File.exist?(
      File.expand_path("../lib/recording_studio_user/flatpack_button_svg_icon.rb", __dir__)
    )
    refute defined?(RecordingStudioUser::FlatpackButtonSvgIcon)
    refute File.exist?(
      File.expand_path("../app/views/recording_studio_user/omniauth/_continue_with_google.html.erb", __dir__)
    )

    assert_includes sign_in_methods, "flat_pack_page_nav"
    assert_includes sign_in_methods, "with_back"
    assert_includes sign_in_methods, "profile_path"
    refute_includes sign_in_methods, "anchor_href"
    refute_includes sign_in_methods, "back_href"
    refute_includes sign_in_methods, "recording_studio_user.profile.close"
    assert_includes sign_in_methods, "FlatPack::List::Component"
    assert_includes sign_in_methods, "FlatPack::Card::Component"
    assert_includes sign_in_methods, "recording_studio_user.omniauth.connect"
    assert_includes sign_in_methods, "recording_studio_user.omniauth.disconnect"
    assert_includes sign_in_methods, "form_with"
    assert_includes sign_in_methods, "!items-center"
    assert_includes sign_in_methods, "inline-flex items-center"
    assert_includes profile_show, "sign_in_methods_profile_path"
    refute_includes profile_edit, "sign_in_methods_profile_path"
    assert_includes profile_edit, "recording_studio_user.profile.subtitle_with_language"
    assert_includes profile_edit, "recording_studio_user.profile.subtitle"
    assert_includes profile_edit, "profile_locale_allowlisted?"
  end

  def test_profile_pages_use_a_page_title_and_show_identity_card
    profile_views = %w[show edit].map do |name|
      File.read(File.expand_path("../app/views/recording_studio_user/profiles/#{name}.html.erb", __dir__))
    end

    profile_views.each do |view|
      assert_includes view, "content_for :title"
      refute_includes view, "anchor_href"
      refute_includes view, "anchor_tooltip"
      refute_includes view, "back_href"
      refute_includes view, "back_tooltip"
      refute_includes view, "recording_studio_user.profile.close"
      refute_includes view, "FlatPack::PageTitle::Component"
      refute_includes view, "recording_studio_page_nav"
      refute_includes view, "recording_studio_page_nav_right"
      refute_includes view, "recording_access_management_link"
      refute_includes view, "Manage access"
    end

    avatar = File.read(File.expand_path("../app/views/recording_studio_user/profiles/_avatar.html.erb", __dir__))
    assert_includes avatar, "FlatPack::Avatar::Component"
    assert_includes avatar, "show_tooltip: false"
    assert_includes avatar, 'class: "rounded-full"'
    refute_includes avatar, "file_field_tag"
    refute_includes avatar, "photo_profile_path"
    refute_includes avatar, "render_parent_attachment"
    refute_includes avatar, "render_attachment_image_slot"
    refute_includes avatar, "render_attachment_file_button"
    refute File.exist?(File.expand_path("../app/views/recording_studio_user/profiles/_photo.html.erb", __dir__))

    show = profile_views.first
    edit = profile_views.last
    assert_includes show, "flat_pack_page_nav"
    refute_includes show, "with_back"
    assert_includes edit, "flat_pack_page_nav"
    assert_includes edit, "with_back"
    assert_includes edit, "profile_path"
    refute_includes show, "notice"
    refute_includes show, "flash["
    refute_includes show, "if notice"
    refute_includes show, "FlatPack::Alert::Component"
    refute_includes show, "Just you."
    refute_includes show, "Your name, email, and photo."
    assert_includes show, "register_page_nav"
    assert_includes show, "profile.change_email"
    assert_includes show, "email_change_enabled?"
    assert_includes show, "ProfileAccess.authorized?"
    assert_includes show, "password_change_enabled?"
    assert_includes show, "profile_password_label"
    assert_includes edit, "register_page_nav"
    assert_includes edit, "profile.change_email"
    assert_includes edit, "email_change_enabled?"
    assert_includes edit, "ProfileAccess.authorized?"
    assert_includes edit, "password_change_enabled?"
    assert_includes edit, "profile_password_label"
    refute_includes edit, "FlatPack::Divider"
    refute_includes show, "page_title.slot"
    assert_includes show, 'render "avatar"'
    assert_includes show, "FlatPack::Card::Component"
    assert_includes show, "shadow: :md"
    assert_includes show, "body_align: :center"
    assert_includes show, "!basis-auto !shrink-0 !overflow-visible"
    assert_includes show, "padding_top: 2"
    assert_includes show, "card.cover"
    assert_includes show, "cover.overlap"
    assert_includes show, "align: :center"
    refute_includes show, "style: :elevated"
    assert_equal 1, show.scan("FlatPack::Grid::Component").size
    assert_includes show, "FlatPack::Grid::Component.new(cols: 2)"
    refute_includes show, "inline-flex"
    refute_includes show, "Cluster"
    refute_includes show, "<dt"
    refute_includes show, "Name"
    refute_includes show, "city"
    refute_includes show, "render_parent_attachment"
    refute_includes show, "render_attachment_image_slot"
    refute_includes show, "render_attachment_file_button"
    refute_includes show, 'turbo_frame_tag "profile-photo"'
    refute_includes show, "attachment-chrome-image_slot"
    refute_includes show, "file_field_tag"
    refute_includes show, "photo_profile_path"
    refute_includes show, "Tidy up"
    refute_includes edit, "The photo lives here too."
    refute_includes edit, 'render "photo"'
    refute_includes edit, "render_parent_attachment"
    refute_includes edit, "render_attachment_image_slot"
    assert_includes edit, 'id="profile-photo"'
    assert_includes edit, "FlatPack::ImageInput::Component"
    assert_includes edit, "profile_image_preview_path(profile_image)"
    assert_includes edit, "profile_image_upload_data(@profile_recording)"
    assert_includes edit, 'name: "profile_image[file]"'
    assert_includes edit, "shape: :circle"
    assert_includes edit, "size: :\"2xl\""
    assert_includes edit, 'id: "profile-background"'
    assert_includes edit, 'name: "profile_background_image[file]"'
    assert_includes edit, "shape: :rounded"
    assert_includes edit, "size: :wide"
    assert_includes edit, "clearable: true"
    refute_includes edit, "render_attachment_file_button"
    refute_includes edit, "FlatPack::Avatar::Component"
    refute_includes edit, "FlatPack::Card::Component"
    assert_includes edit, "recording_studio_user.profile.subtitle_with_language"
    assert_includes edit, "profile_locale_allowlisted?"
    assert_includes edit, 't("recording_studio_user.profile.language")'
    assert_includes edit, 'name: "user[locale]"'
    assert_includes edit, "placeholder: false"
    assert_includes show, "profile_language_name(@profile)"
    assert_includes edit, "FlatPack::Grid::Component.new(cols: 2)"
    assert_includes edit, %(class="mb-8")
    assert_includes edit, "gap-3 pt-4"
    refute_includes edit, %(class="mb-16")
    refute_includes edit, "space-y-8"
    refute_includes edit, "icon_only"
    refute_includes edit, "camera"
    refute_includes edit, "FlatPack::ButtonGroup::Component"
    assert_includes edit, "FlatPack::Button::Component"
    assert_includes edit, "recording_studio_user.profile.update"
    assert_includes edit, "recording_studio_user.profile.cancel"
    assert_includes edit, "FlatPack::TextInput::Component"
    assert_includes edit, "FlatPack::TextArea::Component"
    assert_includes edit, 'name: "user[description]"'
    assert_includes show, "simple_format(@profile.description)"
    assert_includes show, "@profile.description.present?"
    assert_includes edit, "FlatPack::Select::Component"
  end

  def test_gemfiles_pin_attachable_v0220_tag
    [File.expand_path("../Gemfile", __dir__), File.expand_path("dummy/Gemfile", __dir__)].each do |gemfile|
      contents = File.read(gemfile)

      attachable = contents[/gem "recording_studio_attachable".*?tag: "v[\d.]+"/m]

      assert attachable, "expected an attachable GitHub pin"
      assert_includes attachable, 'gem "recording_studio_attachable", "~> 0.46"'
      assert_includes attachable, 'github: "bowerbird-app/RecordingStudio_attachable"'
      assert_includes attachable, 'tag: "v0.50.0"'
      refute_includes attachable, 'tag: "v0.34.0"'
      refute_includes attachable, 'tag: "v0.15.0"'
      refute_includes attachable, 'tag: "v0.13.0"'
      refute_includes attachable, 'tag: "v0.31.0"'
    end

    [File.expand_path("../Gemfile.lock", __dir__), File.expand_path("dummy/Gemfile.lock", __dir__)].each do |lockfile|
      lock = File.read(lockfile)
      assert_includes lock, "tag: v0.50.0"
      assert_includes lock, "37413a294918fa4ea3e665a10dbc3bbd71e281e4"
      assert_includes lock, "recording_studio_attachable (0.50.0)"
      refute_includes lock, "tag: v0.34.0"
      refute_includes lock, "recording_studio_attachable (0.34.0)"
      refute_includes lock, "0286a1af890dbcbbf957c6342427b31abceb3d85"
      refute_includes lock, "recording_studio_attachable (0.15.0)"
      refute_includes lock, "recording_studio_attachable (0.31.0)"
    end

    gemspec = File.read(File.expand_path("../recording_studio_user.gemspec", __dir__))
    assert_includes gemspec, '"recording_studio_attachable", ">= 0.46.0", "< 1"'
  end

  def test_gemfiles_pin_cache_for_suite_and_dummy
    gemfile = File.read(File.expand_path("../Gemfile", __dir__))
    dummy_gemfile = File.read(File.expand_path("dummy/Gemfile", __dir__))
    lock = File.read(File.expand_path("../Gemfile.lock", __dir__))
    dummy_lock = File.read(File.expand_path("dummy/Gemfile.lock", __dir__))
    gemspec = File.read(File.expand_path("../recording_studio_user.gemspec", __dir__))

    assert_includes gemfile, 'gem "recording_studio_cache", "~> 0.8",'
    assert_includes gemfile, 'github: "bowerbird-app/RecordingStudio_cache"'
    assert_includes gemfile, 'tag: "v0.11.0"'
    assert_includes dummy_gemfile, 'gem "recording_studio_cache", "~> 0.8",'
    assert_includes dummy_gemfile, 'github: "bowerbird-app/RecordingStudio_cache"'
    assert_includes dummy_gemfile, 'tag: "v0.11.0"'
    assert_includes lock, "remote: https://github.com/bowerbird-app/RecordingStudio_cache.git"
    assert_includes lock, "tag: v0.11.0"
    assert_includes lock, "b5d176f38105865f90033e4156775355bf8a6f3c"
    assert_includes lock, "recording_studio_cache (0.11.0)"
    assert_includes dummy_lock, "remote: https://github.com/bowerbird-app/RecordingStudio_cache.git"
    assert_includes dummy_lock, "tag: v0.11.0"
    assert_includes dummy_lock, "b5d176f38105865f90033e4156775355bf8a6f3c"
    assert_includes dummy_lock, "recording_studio_cache (0.11.0)"
    assert_includes gemspec, '"recording_studio_cache", ">= 0.5", "< 1"'
  end

  def test_lockfiles_pin_rack_and_dummy_addressable_for_audit
    lock = File.read(File.expand_path("../Gemfile.lock", __dir__))
    dummy_lock = File.read(File.expand_path("dummy/Gemfile.lock", __dir__))

    assert_includes lock, "rack (3.2.9)"
    refute_includes lock, "rack (3.2.8)"
    assert_includes dummy_lock, "rack (3.2.9)"
    refute_includes dummy_lock, "rack (3.2.8)"
    assert_includes dummy_lock, "image_processing (2.2.2)"
    refute_includes dummy_lock, "image_processing (1.14.0)"
    refute_includes dummy_lock, "ruby-vips"
    assert_includes dummy_lock, "addressable (2.10.0)"
    refute_includes dummy_lock, "addressable (2.9.2)"
  end

  def test_gemfiles_pin_accessible_v0241_tag
    [File.expand_path("../Gemfile", __dir__), File.expand_path("dummy/Gemfile", __dir__)].each do |gemfile|
      contents = File.read(gemfile)

      accessible_pin = [
        'gem "recording_studio_accessible", "~> 0.64",',
        'github: "bowerbird-app/RecordingStudio_accessible", tag: "v0.71.0"'
      ].join(" ")
      assert_includes contents, accessible_pin
      refute_includes contents, 'RecordingStudio_accessible", tag: "v0.18.0"'
      assert_includes contents, 'gem "recording_studio_trashable", "~> 1.3"'
      assert_includes contents, 'github: "bowerbird-app/RecordingStudio_trashable"'
      assert_includes contents, 'tag: "v1.4.0"'
      assert_includes contents, 'gem "recording_studio_metrics", "~> 0.10"'
      assert_includes contents, 'github: "bowerbird-app/RecordingStudio_metrics"'
      assert_includes contents, 'tag: "v0.12.0"'
      assert_includes contents, "require: false"
    end

    [File.expand_path("../Gemfile.lock", __dir__), File.expand_path("dummy/Gemfile.lock", __dir__)].each do |lockfile|
      lock = File.read(lockfile)
      assert_includes lock, "tag: v0.71.0"
      assert_includes lock, "d7bae5191a9bcf51a7a2f282d182ea41d34a5c9a"
      assert_includes lock, "recording_studio_accessible (0.71.0)"
      refute_includes lock, "recording_studio_accessible (0.18.0)"
      assert_includes lock, "tag: v1.4.0"
      assert_includes lock, "23e1f99f309d85203d1affa9e311cddb3957e6b5"
      assert_includes lock, "recording_studio_trashable (1.4.0)"
      assert_includes lock, "tag: v0.12.0"
      assert_includes lock, "9ccf4d8acacece8a5da5026b82f2043a5db2c69b"
      assert_includes lock, "recording_studio_metrics (0.12.0)"
    end

    gemspec = File.read(File.expand_path("../recording_studio_user.gemspec", __dir__))
    assert_includes gemspec, '"recording_studio_accessible", ">= 0.64.0", "< 1"'
    assert_includes gemspec, '"recording_studio_metrics", ">= 0.3", "< 1.0"'
    assert_includes gemspec, '"view_component", ">= 4.14", "< 5"'
  end

  def test_gemfiles_pin_recording_studio_for_suite_and_dummy
    gemfile = File.read(File.expand_path("../Gemfile", __dir__))
    dummy_gemfile = File.read(File.expand_path("dummy/Gemfile", __dir__))
    lock = File.read(File.expand_path("../Gemfile.lock", __dir__))
    dummy_lock = File.read(File.expand_path("dummy/Gemfile.lock", __dir__))
    gemspec = File.read(File.expand_path("../recording_studio_user.gemspec", __dir__))

    studio_pin = [
      'gem "recording_studio", "~> 7.8",',
      'github: "bowerbird-app/RecordingStudio", tag: "v7.17.0"'
    ].join(" ")
    assert_includes gemfile, studio_pin
    refute_includes gemfile, 'RecordingStudio", tag: "v4.7.0"'
    assert_includes dummy_gemfile, studio_pin
    refute_includes dummy_gemfile, 'RecordingStudio", tag: "v4.7.0"'
    assert_includes lock, "tag: v7.17.0"
    assert_includes lock, "e46562bd27a417ef0d067a197c9a6fd4120513fd"
    assert_includes lock, "recording_studio (7.17.0)"
    refute_includes lock, "recording_studio (4.7.0)"
    assert_includes lock, "view_component (4.24.0)"
    assert_includes dummy_lock, "tag: v7.17.0"
    assert_includes dummy_lock, "e46562bd27a417ef0d067a197c9a6fd4120513fd"
    assert_includes dummy_lock, "recording_studio (7.17.0)"
    refute_includes dummy_lock, "recording_studio (4.7.0)"
    assert_includes dummy_lock, "view_component (4.24.0)"
    assert_includes gemspec, '"recording_studio", ">= 7.1", "< 8.0"'
  end

  def test_dummy_gemfile_pins_root_switchable_v0114_tag
    gemfile = File.read(File.expand_path("dummy/Gemfile", __dir__))
    lock = File.read(File.expand_path("dummy/Gemfile.lock", __dir__))

    root_switchable_pin = [
      'gem "recording_studio_root_switchable", "~> 0.17",',
      'github: "bowerbird-app/RecordingStudio_root_switchable", tag: "v0.23.0"'
    ].join(" ")
    assert_includes gemfile, root_switchable_pin
    assert_includes lock, "tag: v0.23.0"
    assert_includes lock, "c6a644d1b1e719bd0c7f6dae49d682603e5d285f"
    assert_includes lock, "recording_studio_root_switchable (0.23.0)"
  end

  def test_gemfiles_pin_admin_v270_and_flatpack_01341
    [File.expand_path("../Gemfile", __dir__), File.expand_path("dummy/Gemfile", __dir__)].each do |gemfile|
      contents = File.read(gemfile)

      assert_includes contents, 'gem "recording_studio_admin", "~> 2.34"'
      assert_includes contents, 'github: "bowerbird-app/RecordingStudio_admin"'
      assert_includes contents, 'tag: "v2.35.0"'
      refute_includes contents, 'tag: "v2.3.0"'
      assert_includes contents, 'gem "recording_studio_logs", "~> 0.9"'
      assert_includes contents, 'github: "bowerbird-app/RecordingStudio_logs"'
      assert_includes contents, 'tag: "v0.10.0"'
      assert_includes contents, 'gem "flat_pack", "~> 0.5", github: "bowerbird-app/flatpack", tag: "v0.5.42"'
      refute_includes contents, 'tag: "v0.2.0"'
      refute_includes contents, "d005941bf5a09a51582d5b7418fe5486738474eb"
      refute_includes contents, "d1206e7c515bff9c25c01a2f5c6399d208ba667e"
    end

    [File.expand_path("../Gemfile.lock", __dir__), File.expand_path("dummy/Gemfile.lock", __dir__)].each do |lockfile|
      lock = File.read(lockfile)
      assert_includes lock, "tag: v2.35.0"
      assert_includes lock, "1b3d7a6f71c043a641b6ef65b07f74ae1def58a7"
      assert_includes lock, "recording_studio_admin (2.35.0)"
      refute_includes lock, "recording_studio_admin (2.3.0)"
      assert_includes lock, "tag: v0.10.0"
      assert_includes lock, "9720f3e0d349fc40329799315b4b187107b15960"
      assert_includes lock, "recording_studio_logs (0.10.0)"
      assert_includes lock, "tag: v0.5.42"
      assert_includes lock, "flat_pack (0.5.42)"
      assert_includes lock, "b833cd0c693bc3cdf9797195d9e46c81643a1d8c"
      refute_includes lock, "28aa1546e58ea0d6e5384af381a79c8be574c8a1"
      refute_includes lock, "tag: v0.2.0"
      refute_includes lock, "flat_pack (0.2.0)"
      refute_includes lock, "2286d0f8c494a67f7a71370d2987cfc435b0c430"
      refute_includes lock, "d005941bf5a09a51582d5b7418fe5486738474eb"
      refute_includes lock, "d1206e7c515bff9c25c01a2f5c6399d208ba667e"
      refute_includes lock, "flat_pack (0.1.377)"
    end

    gemspec = File.read(File.expand_path("../recording_studio_user.gemspec", __dir__))
    assert_includes gemspec, '"flat_pack", ">= 0.5.13"'
    assert_includes gemspec, '"recording_studio_admin", ">= 2.34.0", "< 3"'
  end

  def test_dummy_gemfile_pins_notifications_v0320_tag
    gemfile = File.read(File.expand_path("dummy/Gemfile", __dir__))
    lock = File.read(File.expand_path("dummy/Gemfile.lock", __dir__))
    root_gemfile = File.read(File.expand_path("../Gemfile", __dir__))
    root_lock = File.read(File.expand_path("../Gemfile.lock", __dir__))

    assert_includes gemfile, 'gem "recording_studio_notifications", "~> 0.32"'
    assert_includes gemfile, 'github: "bowerbird-app/RecordingStudio_notifications"'
    assert_includes gemfile, 'tag: "v0.33.0"'
    refute_includes gemfile, 'path: "../../vendor/recording_studio_notifications"'
    assert_includes lock, "remote: https://github.com/bowerbird-app/RecordingStudio_notifications.git"
    assert_includes lock, "tag: v0.33.0"
    assert_includes lock, "e97d0e027fb538525cd626150e16b4f84b31a742"
    assert_includes lock, "recording_studio_notifications (0.33.0)"
    assert_includes root_gemfile, 'gem "recording_studio_notifications", "~> 0.32"'
    assert_includes root_gemfile, 'tag: "v0.33.0"'
    assert_includes root_lock, "recording_studio_notifications (0.33.0)"
  end

  def test_ci_uses_recording_studio_user_test_database
    ci = File.read(File.expand_path("../.github/workflows/ci.yml", __dir__))

    assert_includes ci, "POSTGRES_DB: recording_studio_user_test"
    assert_includes ci, "postgres://postgres:postgres@localhost:5432/recording_studio_user_test"
    refute_includes ci, "gem_template_test"
  end

  def test_dummy_gemfile_pins_notifications_email_v080_tag
    gemfile = File.read(File.expand_path("dummy/Gemfile", __dir__))
    lock = File.read(File.expand_path("dummy/Gemfile.lock", __dir__))

    assert_includes gemfile, 'gem "recording_studio_notifications_email", "~> 0.9"'
    assert_includes gemfile, 'github: "bowerbird-app/RecordingStudio_notifications_email"'
    assert_includes gemfile, 'tag: "v0.9.0"'
    refute_includes gemfile, 'path: "../../vendor/recording_studio_notifications_email"'
    assert_includes lock, "remote: https://github.com/bowerbird-app/RecordingStudio_notifications_email.git"
    assert_includes lock, "tag: v0.9.0"
    assert_includes lock, "94101f2f0049230b573737987f52f20c325d3d2e"
    assert_includes lock, "recording_studio_notifications_email (0.9.0)"
    refute_includes lock, "remote: ../../vendor/recording_studio_notifications_email"
  end

  def test_dummy_gemfile_pins_notifications_push_v0120_tag
    gemfile = File.read(File.expand_path("dummy/Gemfile", __dir__))
    lock = File.read(File.expand_path("dummy/Gemfile.lock", __dir__))

    assert_includes gemfile, 'gem "recording_studio_notifications_push", "~> 0.13"'
    assert_includes gemfile, 'github: "bowerbird-app/RecordingStudio_notifications_push"'
    assert_includes gemfile, 'tag: "v0.13.0"'
    refute_includes gemfile, 'path: "../../vendor/recording_studio_notifications_push"'
    assert_includes lock, "remote: https://github.com/bowerbird-app/RecordingStudio_notifications_push.git"
    assert_includes lock, "tag: v0.13.0"
    assert_includes lock, "27f3d5bdda38deadbfab98ce9db72148675672b8"
    assert_includes lock, "recording_studio_notifications_push (0.13.0)"
  end

  def test_dummy_gemfile_pins_api_v0171_tag
    gemfile = File.read(File.expand_path("dummy/Gemfile", __dir__))
    lock = File.read(File.expand_path("dummy/Gemfile.lock", __dir__))

    api_pin = [
      'gem "recording_studio_api", "~> 1.21",',
      'github: "bowerbird-app/RecordingStudio_api", tag: "v1.34.0"'
    ].join(" ")
    assert_includes gemfile, api_pin
    refute_includes gemfile, 'RecordingStudio_api", tag: "v0.11.0"'
    assert_includes lock, "remote: https://github.com/bowerbird-app/RecordingStudio_api.git"
    assert_includes lock, "tag: v1.34.0"
    assert_includes lock, "7dae1d88c7cef9dd8035c1e2eec6d9fbd907d31b"
    assert_includes lock, "recording_studio_api (1.34.0)"
    refute_includes lock, "recording_studio_api (0.11.0)"
    refute_includes lock, "recording_studio_api (1.21.3)"
  end

  def test_dummy_gemfile_pins_mcp_v0232_and_oauth_v0210
    gemfile = File.read(File.expand_path("dummy/Gemfile", __dir__))
    lock = File.read(File.expand_path("dummy/Gemfile.lock", __dir__))

    assert_includes gemfile, 'gem "recording_studio_mcp", "~> 0.58"'
    assert_includes gemfile, 'github: "bowerbird-app/RecordingStudio_mcp"'
    assert_includes gemfile, 'tag: "v0.58.0"'
    assert_includes gemfile, 'gem "recording_studio_oauth", "~> 0.30"'
    assert_includes gemfile, 'github: "bowerbird-app/RecordingStudio_Oauth"'
    assert_includes gemfile, 'tag: "v0.30.0"'
    assert_includes gemfile, 'gem "recording_studio_site_settings", "~> 0.7"'
    assert_includes gemfile, 'github: "bowerbird-app/RecordingStudio_site_settings"'
    assert_includes gemfile, 'tag: "v0.7.1"'
    refute_includes gemfile, 'path: "../../vendor/recording_studio_site_settings"'
    assert_includes lock, "remote: https://github.com/bowerbird-app/RecordingStudio_mcp.git"
    assert_includes lock, "tag: v0.58.0"
    assert_includes lock, "9ac2f8a91726dcdbd9883ee1cd5b10a2c494a899"
    assert_includes lock, "recording_studio_mcp (0.58.0)"
    assert_includes lock, "remote: https://github.com/bowerbird-app/RecordingStudio_Oauth.git"
    assert_includes lock, "tag: v0.30.0"
    assert_includes lock, "621b64859c69525d14f3edb4b89fcd2042ae8a8c"
    assert_includes lock, "recording_studio_oauth (0.30.0)"
    assert_includes lock, "remote: https://github.com/bowerbird-app/RecordingStudio_site_settings.git"
    assert_includes lock, "tag: v0.7.1"
    assert_includes lock, "9e84a3eb633a89f6768653cc5239508f82a725bc"
    assert_includes lock, "recording_studio_site_settings (0.7.1)"
    refute_includes lock, "remote: ../../vendor/recording_studio_site_settings"
  end

  def test_dummy_default_layout_head_sets_rounded_on_html
    head = File.read(File.expand_path("dummy/app/views/recording_studio/_default_layout_head.html.erb", __dir__))

    assert_includes head, 'document.documentElement.setAttribute("data-theme", "rounded")'
    refute_includes head, "stylesheet_link_tag"
    refute_includes head, "recording_studio/default_layout"
  end

  def test_dummy_overrides_attachable_show_without_an_in_view_page_nav
    override = File.read(
      File.expand_path("dummy/app/views/recording_studio_attachable/attachments/show.html.erb", __dir__)
    )

    assert_includes override, "flat_pack_page_nav"
    assert_includes override, "content_for :title"
    refute_includes override, "recording_studio_page_nav"
    refute_includes override, "recording_studio_page_nav_right"
    refute_includes override, "FlatPack::PageNav"
    refute_includes override, "FlatPack::PageTitle::Component"
    refute_includes override, "recording_access_management_link"
    refute_includes override, "Manage access"
    assert_includes override, "FlatPack::TextInput::Component"
  end

  def test_dummy_sidebar_links_the_mounted_profile_helper
    sidebar = File.read(File.expand_path("dummy/app/views/layouts/flat_pack/_sidebar.html.erb", __dir__))

    assert_includes sidebar, 'text: "My profile"'
    assert_includes sidebar, "recording_studio_users.profile_path"
    refute_includes sidebar, "recording_studio_users.admin_path"
    assert_includes sidebar, 'text: "Letters"'
    assert_includes sidebar, "letter_opener_web.letters_path"
    assert_includes sidebar, 'text: "Notifications"'
    assert_includes sidebar, "recording_studio_notifications.notifications_path"
    assert_includes sidebar, 'text: "Notification settings"'
    assert_includes sidebar, "recording_studio_notifications.settings_path"
    assert_includes sidebar, 'text: "Push devices"'
    assert_includes sidebar, "recording_studio_notifications_push.devices_path"
  end

  def test_dummy_importmap_pins_recording_studio_admin_controllers
    importmap = File.read(File.expand_path("dummy/config/importmap.rb", __dir__))

    assert_includes importmap, "RecordingStudioAdmin::Engine.root.join"
    assert_includes importmap, 'under: "controllers/recording_studio_admin"'
    assert_includes importmap, 'to: "recording_studio_admin/controllers"'
    assert_includes importmap, 'pin "@rails/activestorage"'
    assert_includes importmap, 'under: "controllers/recording_studio_attachable"'
    assert_includes importmap, "RecordingStudioTermsAndConditions::Engine.root.join"
    assert_includes importmap, 'under: "controllers/recording_studio_terms_and_conditions"'
  end

  def test_dummy_eagerly_loads_notifications_stimulus_controllers
    controllers = File.read(File.expand_path("dummy/app/javascript/controllers/index.js", __dir__))

    assert_includes controllers, 'eagerLoadControllersFrom("controllers/recording_studio_notifications", application)'
    assert_includes controllers,
                    'eagerLoadControllersFrom("controllers/recording_studio_notifications_push", application)'
  end

  def test_dummy_importmap_pins_flat_pack_controllers_for_stimulus
    importmap = File.read(File.expand_path("dummy/config/importmap.rb", __dir__))

    assert_includes importmap, 'under: "controllers/flat_pack"'
    assert_includes importmap, 'to: "flat_pack/controllers"'
    assert_includes importmap, 'pin "flat_pack/local_time"'
  end

  def test_dummy_application_loads_turbo_for_admin_frames
    importmap = File.read(File.expand_path("dummy/config/importmap.rb", __dir__))
    application = File.read(File.expand_path("dummy/app/javascript/application.js", __dir__))

    assert_includes importmap, 'pin "@hotwired/turbo-rails", to: "turbo.min.js"'
    assert_includes application, 'import "@hotwired/turbo-rails"'
    assert_includes application, 'import { initLocalTimes } from "flat_pack/local_time"'
    assert_includes application, 'import * as ActiveStorage from "@rails/activestorage"'
    assert_includes application, "ActiveStorage.start()"
  end

  def test_dummy_tailwind_imports_generated_gem_sources
    css = File.read(File.expand_path("dummy/app/assets/tailwind/application.css", __dir__))
    procfile = File.read(File.expand_path("dummy/Procfile.dev", __dir__))

    assert_includes css, '@import "./gem_sources.css"'
    assert_includes procfile, "tailwindcss:watch[always]"
  end

  def test_dummy_omniauth_placeholders_do_not_require_a_master_key
    initializer = File.read(
      File.expand_path("dummy/config/initializers/recording_studio_user.rb", __dir__)
    )

    assert_includes initializer, "providers_from_credentials"
    assert_includes initializer, "Dummy::OmniauthFallbacks.providers"
    assert_includes initializer, "google_oauth2:"
    assert_includes initializer, "microsoft_graph:"
    assert_includes initializer, "apple:"
    assert_includes initializer, "linkedin:"
    assert_includes initializer, "instagram:"
    assert_includes initializer, "client_id: PLACEHOLDER"
    assert_includes initializer, "Rails.env.test?"
    refute_includes initializer, "ENV["
    refute_includes initializer, "config.omniauth_providers = {}"
  end
end
