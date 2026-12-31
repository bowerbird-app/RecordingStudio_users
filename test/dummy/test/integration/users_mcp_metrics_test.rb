# frozen_string_literal: true

require "test_helper"

class UsersMcpMetricsTest < ActiveSupport::TestCase
  include AccessGrantTestHelper
  WINDOW_ARGUMENTS = %w[end end_at from interval start start_at to].freeze
  PLAIN_METRICS = %w[users-by_method users-confirmation users-total].freeze
  SERIES_METRICS = %w[users-signups users-total_over_time].freeze
  OTP_SERIES_METRIC = "otp_challenges-failed_over_time"
  OPERATIONS_METRICS = (PLAIN_METRICS + SERIES_METRICS + [OTP_SERIES_METRIC]).freeze

  setup do
    @staff = RecordingStudioUser.create_user!(
      email: "mcp-staff-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Mcp",
      last_name: "Staff",
      time_zone: "UTC",
      confirm: true
    )
    Current.actor = @staff
    @admin_root = RecordingStudio.create_root_recording!(AdminRoot.find_or_create_by!(name: "Admin"))
    @other_admin = RecordingStudio.create_root_recording!(AdminRoot.find_or_create_by!(name: "Other admin"))
    grant!(@admin_root, @staff, :admin)
    grant!(@other_admin, @staff, :admin)
    Dummy::SignupTerms.ensure_live!(actor: @staff)
    @viewer_grant = operations_grant(access_point: @admin_root, role: :view, name: "Users metrics viewer")
    @denied_grant = operations_grant(access_point: @other_admin, role: :view, name: "Users metrics other admin")
  end

  teardown do
    Current.actor = nil
  end

  test "oauth migrations stay off the dummy migrate path" do
    paths = ActiveRecord::Tasks::DatabaseTasks.migrations_paths
    oauth_migrate = RecordingStudioOauth::Engine.root.join("db/migrate").cleanpath
    refute paths.any? { |path| Pathname.new(path).cleanpath == oauth_migrate }

    versions = paths.flat_map { |path| Dir[File.join(path, "*.rb")] }.map { |file| File.basename(file)[/\A\d+/] }
    assert_empty versions.tally.select { |_version, count| count > 1 }
  end

  test "tool_names matches registered metrics when the users table is missing" do
    original_class_name = RecordingStudioUser.config.user_class_name
    missing = Class.new(User) do
      def self.table_exists?
        false
      end
    end
    Object.const_set(:UsersTableMissing, missing)
    RecordingStudioUser.config.user_class_name = "UsersTableMissing"
    RecordingStudioMetrics.registry.reset!
    RecordingStudioUser::Metrics.register!

    names = RecordingStudioUser::McpCopy.tool_names(api: :operations)
    registered = (
      RecordingStudioMetrics.for_resource(:users) +
      RecordingStudioMetrics.for_resource(:otp_challenges)
    ).map { |definition| definition.identifier.tr(".", "-") }

    assert_equal registered.sort, names.sort
    refute_includes names, "users-confirmation"
  ensure
    RecordingStudioUser.config.user_class_name = original_class_name if original_class_name
    Object.send(:remove_const, :UsersTableMissing) if Object.const_defined?(:UsersTableMissing, false)
    RecordingStudioMetrics.registry.reset!
    RecordingStudioUser::Metrics.register!
  end

  test "operations viewer sees one tool per users metric" do
    surface = RecordingStudioMcp::ToolSurface.for(access_grant: @viewer_grant)
    names = RecordingStudioUser::McpCopy.tool_names(api: :operations)

    assert_equal OPERATIONS_METRICS.sort, names.sort
    names.each do |name|
      assert_includes surface.tool_names, name
      assert_equal true, surface.read_only_tool?(name)
    end

    PLAIN_METRICS.each do |name|
      assert_equal [], argument_names(surface, name)
    end

    SERIES_METRICS.each do |name|
      assert_equal WINDOW_ARGUMENTS, argument_names(surface, name)
      assert_equal %w[day week month year], argument(surface, name, :interval).fetch(:enum)
    end

    otp_arguments = argument_names(surface, OTP_SERIES_METRIC)
    WINDOW_ARGUMENTS.each { |argument| assert_includes otp_arguments, argument }

    (PLAIN_METRICS + SERIES_METRICS).each do |name|
      properties = argument_names(surface, name)
      refute_includes properties, "group_by"
      refute_includes properties, "filters"
    end
  end

  test "MCP metric tools show catalog titles and descriptions" do
    surface = RecordingStudioMcp::ToolSurface.for(access_grant: @viewer_grant)
    catalog = {
      "users-total" => "users.total",
      "users-signups" => "users.signups",
      "users-total_over_time" => "users.total_over_time",
      "users-by_method" => "users.by_method",
      "users-confirmation" => "users.confirmation",
      "otp_challenges-failed_over_time" => "otp_challenges.failed_over_time"
    }

    catalog.each do |tool_name, identifier|
      definition = RecordingStudioMetrics.find(identifier)
      metric = surface.metric_tool(tool_name)
      listed = tool_definition(surface, tool_name)
      assert metric, tool_name
      assert_equal definition.title, metric.title
      assert_equal definition.description, metric.description
      assert_equal definition.title, listed[:title] || listed["title"]
      shown = listed[:description] || listed["description"]
      assert_equal definition.description.presence || definition.title, shown
      assert_includes definition.title, "method" if tool_name == "users-by_method"
      refute_includes definition.title, "registered_with"
      refute_includes definition.description, "view access to the admin area"
      refute_includes definition.description, "edit access to the admin area"
    end
  end

  test "users index tool schema exposes page and per_page and they page" do
    stamp = Time.utc(2026, 11, 11, 15, 0, 0)
    3.times do |index|
      RecordingStudioUser.create_user!(
        email: "mcp-page-#{index}-#{SecureRandom.hex(4)}@example.com",
        password: "Password123!",
        first_name: "Page#{index}",
        last_name: "User",
        time_zone: "UTC",
        confirm: true
      ).update_columns(created_at: stamp + index.seconds, updated_at: stamp + index.seconds)
    end
    surface = RecordingStudioMcp::ToolSurface.for(access_grant: @viewer_grant)
    names = argument_names(surface, "users")
    assert_includes names, "page"
    assert_includes names, "per_page"
    refute_includes names, "pagination_token"
    refute_includes names, "limit"
    assert_equal "string", argument(surface, "users", :page).fetch(:type)
    assert_equal "string", argument(surface, "users", :per_page).fetch(:type)
    schema = tool_schema(surface, "users")
    refute_equal false, schema_additional_properties(schema)
    refute_includes Array(schema[:required] || schema["required"]).map(&:to_s), "page"
    refute_includes Array(schema[:required] || schema["required"]).map(&:to_s), "per_page"

    ordered_ids = User.order(created_at: :desc).pluck(:id).map(&:to_s)
    first = RecordingStudioMcp::Dispatcher.call(
      tool_name: "users",
      arguments: { "page" => 1, "per_page" => 2 },
      access_grant: @viewer_grant
    )
    assert_equal false, first.fetch(:isError)
    records = first.dig(:structuredContent, "records")
    meta = first.dig(:structuredContent, "meta")
    assert_equal 2, records.length
    assert_equal 1, meta.fetch("page")
    assert_equal 2, meta.fetch("per_page")
    assert_equal User.count, meta.fetch("total_count")
    first_ids = records.map { |row| row.fetch("id") }
    assert_equal ordered_ids[0, 2], first_ids

    second = RecordingStudioMcp::Dispatcher.call(
      tool_name: "users",
      arguments: { "page" => 2, "per_page" => 2 },
      access_grant: @viewer_grant
    )
    assert_equal false, second.fetch(:isError)
    second_ids = second.dig(:structuredContent, "records").map { |row| row.fetch("id") }
    assert_equal ordered_ids[2, 2], second_ids

    clamped = RecordingStudioMcp::Dispatcher.call(
      tool_name: "users",
      arguments: { "page" => 1, "per_page" => 500 },
      access_grant: @viewer_grant
    )
    assert_equal false, clamped.fetch(:isError)
    clamped_meta = clamped.dig(:structuredContent, "meta")
    assert_equal 100, clamped_meta.fetch("per_page")
    assert_equal [User.count, 100].min, clamped.dig(:structuredContent, "records").length
  end

  test "users index ignores unknown keys and non-integer page as GET does" do
    unknown = RecordingStudioMcp::Dispatcher.call(
      tool_name: "users",
      arguments: { "page" => 1, "not_a_real_field" => "boom" },
      access_grant: @viewer_grant
    )
    assert_equal false, unknown.fetch(:isError)
    unknown_meta = unknown.dig(:structuredContent, "meta")
    assert_equal 1, unknown_meta.fetch("page")
    endpoint = RecordingStudioApi.registered_endpoint(:users, api: :operations)
    ignored = endpoint.input_contract.call(page: 1, not_a_real_field: "boom")
    assert ignored.success?
    assert_equal "boom", ignored.value[:not_a_real_field]

    garbled = RecordingStudioMcp::Dispatcher.call(
      tool_name: "users",
      arguments: { "page" => "abc" },
      access_grant: @viewer_grant
    )
    assert_equal false, garbled.fetch(:isError)
    assert_equal 1, garbled.dig(:structuredContent, "meta").fetch("page")
    coerced = endpoint.input_contract.call(page: "abc")
    assert coerced.success?
    assert_equal "abc", coerced.value[:page]
  end

  test "users_create and users_update tool schemas list writable fields" do
    surface = RecordingStudioMcp::ToolSurface.for(access_grant: @viewer_grant)

    create_names = argument_names(surface, "users_create")
    %w[email password password_confirmation first_name last_name time_zone additional_profile_attributes locale].each do |name|
      assert_includes create_names, name
    end
    create_email = argument(surface, "users_create", :email)
    assert_equal "string", create_email.fetch(:type)
    create_required = surface.tool_definitions.find { |tool| tool.fetch(:name) == "users_create" }.dig(:inputSchema, :required)
    assert_includes Array(create_required).map(&:to_s), "email"
    refute_includes Array(create_required).map(&:to_s), "password"

    update_names = argument_names(surface, "users_update")
    %w[id email first_name last_name time_zone additional_profile_attributes locale].each do |name|
      assert_includes update_names, name
    end
    refute_includes update_names, "password"
    update_required = surface.tool_definitions.find { |tool| tool.fetch(:name) == "users_update" }.dig(:inputSchema, :required)
    assert_includes Array(update_required).map(&:to_s), "id"
    refute_includes Array(update_required).map(&:to_s), "email"

    create_schema = tool_schema(surface, "users_create")
    update_schema = tool_schema(surface, "users_update")
    assert_equal false, schema_additional_properties(create_schema)
    assert_equal false, schema_additional_properties(update_schema)

    profile_show_names = argument_names(surface, "profile_show")
    assert_includes profile_show_names, "id"
    refute_includes profile_show_names, "time_zone"

    profile_update_names = argument_names(surface, "profile_update")
    %w[id email first_name last_name].each do |name|
      assert_includes profile_update_names, name
    end
    refute_includes profile_update_names, "time_zone"
    refute_includes profile_update_names, "avatar"
    refute_includes profile_update_names, "locale"
    profile_update_schema = tool_schema(surface, "profile_update")
    assert_equal false, schema_additional_properties(profile_update_schema)
  end

  test "users_create and users_update reject unknown arguments and still accept declared fields" do
    email = "mcp-known-#{SecureRandom.hex(4)}@example.com"
    create_unknown = RecordingStudioMcp::Dispatcher.call(
      tool_name: "users_create",
      arguments: {
        "email" => email,
        "password" => "Password123!",
        "first_name" => "Ada",
        "locale" => "fr",
        "not_a_real_field" => "boom"
      },
      access_grant: editor_grant
    )
    assert_equal true, create_unknown.fetch(:isError)
    assert_match(/Invalid input for endpoint users_create/, create_unknown.dig(:content, 0, :text).to_s)
    assert_contract_unknown_parameter(:users_create, { email: email, not_a_real_field: "boom" }, "not_a_real_field")
    assert_nil User.find_by(email: email)

    created = RecordingStudioMcp::Dispatcher.call(
      tool_name: "users_create",
      arguments: {
        "email" => email,
        "password" => "Password123!",
        "first_name" => "Ada",
        "locale" => "fr"
      },
      access_grant: editor_grant
    )
    assert_equal false, created.fetch(:isError)
    user_id = created.dig(:structuredContent, "id")
    assert_equal "Ada", created.dig(:structuredContent, "first_name")
    assert_equal "fr", created.dig(:structuredContent, "additional_profile_attributes", "locale")

    update_unknown = RecordingStudioMcp::Dispatcher.call(
      tool_name: "users_update",
      arguments: {
        "id" => user_id,
        "first_name" => "Grace",
        "locale" => "en",
        "not_a_real_field" => "boom"
      },
      access_grant: editor_grant
    )
    assert_equal true, update_unknown.fetch(:isError)
    assert_match(/Invalid input for endpoint users_update/, update_unknown.dig(:content, 0, :text).to_s)
    assert_contract_unknown_parameter(:users_update, { id: user_id, first_name: "Grace", not_a_real_field: "boom" }, "not_a_real_field")

    updated = RecordingStudioMcp::Dispatcher.call(
      tool_name: "users_update",
      arguments: {
        "id" => user_id,
        "first_name" => "Grace",
        "locale" => "en"
      },
      access_grant: editor_grant
    )
    assert_equal false, updated.fetch(:isError)
    assert_equal "Grace", updated.dig(:structuredContent, "first_name")
    assert_equal "en", updated.dig(:structuredContent, "additional_profile_attributes", "locale")

    shown = RecordingStudioMcp::Dispatcher.call(
      tool_name: "profile_show",
      arguments: { "id" => user_id },
      access_grant: editor_grant
    )
    assert_equal false, shown.fetch(:isError)
    assert_equal "Grace", shown.dig(:structuredContent, "first_name")
    assert_equal email, shown.dig(:structuredContent, "email")
    assert shown.fetch(:structuredContent).key?("avatar")
    refute shown.fetch(:structuredContent).key?("time_zone")
    refute shown.fetch(:structuredContent).key?("location")

    renamed = RecordingStudioMcp::Dispatcher.call(
      tool_name: "profile_update",
      arguments: { "id" => user_id, "first_name" => "Ada", "last_name" => "Lovelace" },
      access_grant: editor_grant
    )
    assert_equal false, renamed.fetch(:isError)
    assert_equal "Ada", renamed.dig(:structuredContent, "first_name")
    assert_equal "Lovelace", renamed.dig(:structuredContent, "last_name")

    email_rejected = RecordingStudioMcp::Dispatcher.call(
      tool_name: "profile_update",
      arguments: { "id" => user_id, "email" => "nope@example.com" },
      access_grant: editor_grant
    )
    assert_equal true, email_rejected.fetch(:isError)
    assert_match(/email cannot be changed/, email_rejected.dig(:content, 0, :text).to_s)

    still_user = RecordingStudioMcp::Dispatcher.call(
      tool_name: "users_show",
      arguments: { "id" => user_id },
      access_grant: editor_grant
    )
    assert_equal false, still_user.fetch(:isError)
    assert_equal "Ada", still_user.dig(:structuredContent, "first_name")
    assert_equal "en", still_user.dig(:structuredContent, "additional_profile_attributes", "locale")
    refute still_user.fetch(:structuredContent).key?("avatar")
  end

  test "users total runs through api authorize" do
    RecordingStudioUser.create_user!(
      email: "mcp-counted-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Counted",
      last_name: "Person",
      time_zone: "UTC",
      confirm: true
    )
    hidden = RecordingStudioMcp::ToolSurface.for(access_grant: @denied_grant)
    refute_includes hidden.tool_names, "users-total"

    result = RecordingStudioMcp::Dispatcher.call(
      tool_name: "users-total",
      arguments: {},
      access_grant: @viewer_grant
    )
    assert_equal false, result.fetch(:isError)
    assert_equal "users.total", result.dig(:structuredContent, "metric")
    assert_equal User.count, result.dig(:structuredContent, "value")

    tool = RecordingStudioMcp::MetricTools.collect_catalog(
      RecordingStudioMcp::Catalog.new(api: "operations"),
      @viewer_grant
    ).find { |candidate| candidate.name.to_s == "users-total" }
    error = assert_raises(RecordingStudioApi::AuthorizationError) do
      RecordingStudioMcp::MetricTools.execute(tool, {}, @denied_grant)
    end
    assert_equal "Not authorized to run this metric", error.message

    grouped = RecordingStudioMcp::Dispatcher.call(
      tool_name: "users-signups",
      arguments: { "group_by" => "registered_with" },
      access_grant: @viewer_grant
    )
    filtered = RecordingStudioMcp::Dispatcher.call(
      tool_name: "users-total",
      arguments: { "filters" => {} },
      access_grant: @viewer_grant
    )
    assert_equal "Unknown argument group_by. Send a support ticket about this problem?", grouped.dig(:content, 0, :text)
    assert_equal "Unknown argument filters. Send a support ticket about this problem?", filtered.dig(:content, 0, :text)
  end

  private

  def editor_grant
    @editor_grant ||= operations_grant(access_point: @admin_root, role: :edit, name: "Users editor")
  end

  def tool_definition(surface, name)
    surface.tool_definitions.find { |tool| (tool[:name] || tool["name"]).to_s == name }
  end

  def tool_schema(surface, name)
    tool_definition(surface, name).fetch(:inputSchema)
  end

  def schema_additional_properties(schema)
    return schema[:additionalProperties] if schema.key?(:additionalProperties)
    return schema["additionalProperties"] if schema.key?("additionalProperties")

    nil
  end

  def assert_contract_unknown_parameter(endpoint_name, params, field)
    endpoint = RecordingStudioApi.registered_endpoint(endpoint_name, api: :operations)
    result = endpoint.input_contract.call(params)
    refute result.success?
    assert(result.errors.any? { |entry| entry.include?("Unknown parameters") && entry.include?(field) })
  end

  def argument_names(surface, name)
    argument_properties(surface, name).keys.map(&:to_s).sort
  end

  def argument(surface, name, key)
    argument_properties(surface, name).fetch(key)
  end

  def argument_properties(surface, name)
    surface.tool_definitions.find { |tool| tool.fetch(:name) == name }.dig(:inputSchema, :properties)
  end

  def operations_grant(access_point:, role:, name:)
    original = RecordingStudioAccessible.configuration.access_management_authorizer
    RecordingStudioAccessible.configuration.access_management_authorizer = ->(**) { true }
    result = RecordingStudioApi::Services::ProvisionApiClient.call(
      access_point_recording: access_point,
      manager_actor: @staff,
      role: role,
      name: "#{name} #{SecureRandom.hex(4)}"
    )
    raise result.error unless result.success?

    payload = result.value
    RecordingStudioApi::AccessGrant.new(
      api_client: payload.fetch(:api_client),
      credential: payload.fetch(:credential),
      access_recording: payload.fetch(:access_recording),
      root_recording: payload.fetch(:access_recording).root_recording
    )
  ensure
    RecordingStudioAccessible.configuration.access_management_authorizer = original
  end

  def grant!(recording, actor, role)
    return if RecordingStudioAccessible.authorized?(actor: actor, recording: recording, role: role)

    if role.to_s == "admin"
      bootstrap_owner_access!(actor, recording)
      return if RecordingStudioAccessible.authorized?(actor: actor, recording: recording, role: role)
    end

    with_open_access_authorizer do
      result = RecordingStudioAccessible.grant_access(
        recording: recording,
        actor: actor,
        role: role,
        manager_actor: grant_manager_for(recording, role)
      )
      raise result.error if result.failure?
    end
  end

  def grant_manager_for(recording, role)
    [@staff, User.find_by(email: "admin@admin.com")].compact.find do |manager|
      RecordingStudioAccessible::RoleCeiling.allowed?(recording: recording, manager: manager, role: role)
    end || @staff
  end
end
