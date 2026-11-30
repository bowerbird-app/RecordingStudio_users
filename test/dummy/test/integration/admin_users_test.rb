# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class AdminUsersTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @admin = create_user("admin-users-#{SecureRandom.hex(4)}@example.com")
    @admin_root = AdminRoot.find_or_create_by!(name: "Admin")
    @admin_recording = RecordingStudio.create_root_recording!(@admin_root)
  end

  test "registers the reusable users section and its metric" do
    assert_equal RecordingStudioUser::Admin::UsersSection, RecordingStudioAdmin.section_for("users")
    assert_equal RecordingStudioUser::Admin::UsersScreen, RecordingStudioAdmin.screen_for("recording_studio_users")
    assert RecordingStudioAdmin.widget_for("widgets.users.total")
    assert_equal :site, RecordingStudioUser::Admin::UsersScreen.blast_radius
    assert_equal :site, RecordingStudioUser::Admin::UsersSection.blast_radius
  end

  test "section links to the RecordingStudioAdmin screen and the widget uses the mounted admin path" do
    assert_equal "/recording_studio_users/admin", RecordingStudioUser.mounted_admin_path
    section_source = File.read(RecordingStudioUser::Engine.root.join("lib/recording_studio_user/admin.rb"))
    assert_includes section_source, 'admin_screen_path("recording_studio_users")'
    assert_includes section_source, "RecordingStudioUser.mounted_admin_path"
  end

  test "rejects an actor without access and permits the site admin" do
    sign_in @admin
    get recording_studio_users.admin_path
    assert_response :forbidden

    bootstrap_owner_access!(@admin, @admin_recording)

    get recording_studio_users.admin_path
    assert_redirected_to "/admin/screens/recording_studio_users"

    follow_redirect!
    assert_response :success
    assert_includes response.body, "Users"
    assert_includes response.body, "Total users"
    assert_select "turbo-frame#screen-chart[src*='/admin/screens/recording_studio_users/chart']", count: 1
    assert_select "turbo-frame#screen-table[src*='/admin/screens/recording_studio_users/table']", count: 1

    get "/admin/screens/recording_studio_users/chart"

    assert_response :success
    assert_includes response.body, "Users over time"
  end

  test "requires RecordingStudioAccessible permission for screen data" do
    sign_in @admin

    [
      "/admin/screens/recording_studio_users",
      "/admin/screens/recording_studio_users/chart",
      "/admin/screens/recording_studio_users/table",
      "/admin/screens/recording_studio_users/table_count",
      "/admin/screens/recording_studio_users/widgets/widgets.users.total"
    ].each do |path|
      get path
      assert_response :forbidden, path
    end
  end

  test "renders the read-only users table for an authorized actor" do
    user = create_user("view-user-#{SecureRandom.hex(4)}@example.com")
    sign_in @admin
    bootstrap_owner_access!(@admin, @admin_recording)

    get "/admin/screens/recording_studio_users/table"

    assert_response :success
    assert_includes response.body, user.email
    assert_includes response.body, "Name"
    assert_includes response.body, "Email"
    assert_includes response.body, "Created at"
    refute_includes response.body, "Time zone"
    refute_includes response.body, "Edit user"
    refute_includes response.body, "Admin status"
    refute_includes response.body, "Role"
  end

  test "page visits to frame endpoints land on a styled page instead of a bare partial" do
    sign_in @admin
    bootstrap_owner_access!(@admin, @admin_recording)

    {
      "/admin/screens/recording_studio_users/chart" => "/admin/screens/recording_studio_users",
      "/admin/screens/recording_studio_users/table" => "/admin/screens/recording_studio_users",
      "/admin/screens/recording_studio_users/table_count" => "/admin/screens/recording_studio_users",
      "/admin/screens/recording_studio_users/widgets/widgets.users.total" =>
        "/admin/screens/recording_studio_users",
      "/admin/sections/users/widgets/widgets.users.total" => "/admin/sections/users"
    }.each do |frame_path, owning_page|
      get frame_path, headers: { "Sec-Fetch-Dest" => "document" }

      assert_redirected_to owning_page, frame_path
      follow_redirect!

      assert_response :success, frame_path
      assert_select "html", { count: 1 }, frame_path
      assert_select %(link[rel="stylesheet"][href*="flat_pack/variables"]), { count: 1 }, frame_path
      assert_select %(link[rel="stylesheet"][href*="tailwind"]), { count: 1 }, frame_path
    end
  end

  test "a frame page visit keeps the query string so filters and sorting survive" do
    sign_in @admin
    bootstrap_owner_access!(@admin, @admin_recording)

    get "/admin/screens/recording_studio_users/table",
        params: { sort: "email", direction: "asc" },
        headers: { "Sec-Fetch-Dest" => "document" }

    assert_redirected_to "/admin/screens/recording_studio_users?direction=asc&sort=email"
  end

  test "turbo frame fetches still receive the bare fragment" do
    sign_in @admin
    bootstrap_owner_access!(@admin, @admin_recording)

    get "/admin/screens/recording_studio_users/table", headers: { "Turbo-Frame" => "screen-table" }

    assert_response :success
    assert_includes response.body, "<turbo-frame"
    refute_includes response.body, "<html"
  end

  test "renders mounted profile links from the shared admin sidebar layout" do
    admin_surface = RecordingStudioAdmin.configuration.surface(:admin)
    original_layout = admin_surface.layout
    admin_surface.layout = "flat_pack_sidebar"
    sign_in @admin
    bootstrap_owner_access!(@admin, @admin_recording)

    get "/admin/screens/recording_studio_users"

    assert_response :success
    assert_select %(a[href="/recording_studio_users/profile"]), count: 1
    assert_select %(a[href="/recording_studio_users/admin"]), count: 0
  ensure
    admin_surface.layout = original_layout
  end

  test "users over time series counts every user when there is more than one page" do
    freeze = Time.utc(2026, 10, 8, 12, 0, 0)
    51.times do |index|
      create_user(
        "chart-page-#{index}-#{SecureRandom.hex(4)}@example.com",
        created_at: freeze
      )
    end

    relation = RecordingStudioUser.config.user_class.order(created_at: :desc)
    assert_operator relation.count, :>, 50
    series = RecordingStudioUser::Admin.user_creation_series(relation)
    counted = series.sum { |point| point[:y] }

    assert_equal relation.count, counted
    assert_equal User.count, counted
    assert_equal User.count, RecordingStudioUser.config.user_class.count
  end

  test "builds user creation series from an ordered relation" do
    create_user("series-a-#{SecureRandom.hex(4)}@example.com")
    create_user("series-b-#{SecureRandom.hex(4)}@example.com")

    series = RecordingStudioUser::Admin.user_creation_series(User.order(created_at: :desc))

    assert series.all? { |point| point.key?(:x) && point.key?(:y) }
    assert series.all? { |point| point[:x].is_a?(String) }
    assert series.all? { |point| point[:y].is_a?(Integer) }
  end

  test "paginates the users table" do
    51.times { |index| create_user("pagination-#{index}-#{SecureRandom.hex(4)}@example.com") }
    sign_in @admin
    bootstrap_owner_access!(@admin, @admin_recording)

    get "/admin/screens/recording_studio_users/table"

    assert_response :success
    assert_select "table tbody tr", count: 50

    get "/admin/screens/recording_studio_users/table", params: { page: 2 }

    assert_response :success
    page_two_rows = css_select("table tbody tr").count
    assert_operator page_two_rows, :>, 0
    assert_operator page_two_rows, :<=, 50
  end

  test "users administration goes through the Admin root and Accessible, not user.admin?" do
    admin_controller = File.read(
      RecordingStudioUser::Engine.root.join("app/controllers/recording_studio_user/admin/users_controller.rb")
    )
    admin_definitions = File.read(RecordingStudioUser::Engine.root.join("lib/recording_studio_user/admin.rb"))

    assert_includes admin_controller, "RecordingStudioAdmin::Authorization.authorize!"
    refute_includes admin_controller, "user.admin?"
    refute_includes admin_controller, "current_user.admin"
    refute_includes admin_definitions, "user.admin?"
    refute_includes admin_definitions, "can_access?"
  end

  test "a missing date range defaults to the last 4 weeks" do
    window = last_4_weeks_window
    recent = create_user("recent-#{SecureRandom.hex(4)}@example.com", created_at: Time.current)
    on_first_day = create_user(
      "edge-#{SecureRandom.hex(4)}@example.com",
      created_at: window.begin.in_time_zone.change(hour: 12)
    )
    before_window = create_user(
      "old-#{SecureRandom.hex(4)}@example.com",
      created_at: (window.begin - 1).in_time_zone.change(hour: 12)
    )
    sign_in @admin
    bootstrap_owner_access!(@admin, @admin_recording)

    get "/admin/screens/recording_studio_users/table"

    assert_response :success
    assert_includes response.body, recent.email
    assert_includes response.body, on_first_day.email
    refute_includes response.body, before_window.email

    get "/admin/screens/recording_studio_users/table", params: { start_date: "", end_date: "" }

    assert_response :success
    assert_includes response.body, recent.email
    refute_includes response.body, before_window.email
  end

  test "an explicit date range overrides the last 4 weeks default" do
    window = last_4_weeks_window
    recent = create_user("kept-#{SecureRandom.hex(4)}@example.com", created_at: Time.current)
    outside = create_user(
      "picked-#{SecureRandom.hex(4)}@example.com",
      created_at: (window.begin - 10).in_time_zone.change(hour: 12)
    )
    day = (window.begin - 10)
    sign_in @admin
    bootstrap_owner_access!(@admin, @admin_recording)

    get "/admin/screens/recording_studio_users/table", params: {
      start_date: day.iso8601,
      end_date: day.iso8601
    }

    assert_response :success
    assert_includes response.body, outside.email
    refute_includes response.body, recent.email

    get "/admin/screens/recording_studio_users/table", params: { date_range_preset: "today" }

    assert_response :success
    assert_includes response.body, recent.email
    refute_includes response.body, outside.email
  end

  test "the last 4 weeks preset is selected when no range is given" do
    window = last_4_weeks_window
    sign_in @admin
    bootstrap_owner_access!(@admin, @admin_recording)

    get "/admin/screens/recording_studio_users"

    assert_response :success
    assert_equal Date.current, window.end
    assert_equal 28, (window.end - window.begin).to_i + 1
    assert_select "input[name='start_date'][value='#{window.begin.iso8601}']"
    assert_select "input[name='end_date'][value='#{window.end.iso8601}']"
    assert_select "input[name='date_range_preset'][value='last_4_weeks']"
    assert_select "input[value='Last 4 weeks']"
    assert_select "[data-flat-pack-date-picker-preset='last_4_weeks']"
  end

  test "the gem does not add an outer card around the admin screen" do
    sign_in @admin
    bootstrap_owner_access!(@admin, @admin_recording)

    get recording_studio_users.admin_path
    follow_redirect!

    refute_includes File.read(RecordingStudioUser::Engine.root.join("lib/recording_studio_user/admin.rb")),
                    "FlatPack::Card::Component"
    refute_includes File.read(RecordingStudioUser::Engine.root.join("app/controllers/recording_studio_user/admin/users_controller.rb")),
                    "FlatPack::Card::Component"
  end

  private

  def last_4_weeks_window
    period = RecordingStudioAdmin::Period.from_preset_key(
      RecordingStudioUser::Admin::DateRangeFilter::DEFAULT_PRESET,
      reference_date: Date.current
    )
    period.start_date..period.end_date
  end

  def create_user(email, created_at: nil)
    user = User.new(
      email: email,
      password: "Password123!",
      password_confirmation: "Password123!",
      registered_with: "password",
      created_at: created_at,
      updated_at: created_at
    )
    user.skip_confirmation! if user.respond_to?(:skip_confirmation!)
    user.save!
    user
  end
end
