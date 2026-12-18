# frozen_string_literal: true

require "test_helper"

class UsersOperationsApiTest < ActionDispatch::IntegrationTest
  include ProfileImageTestHelper
  PUBLIC_ROOT = "/recording_studio_api/api/v1"
  OPERATIONS_ROOT = "/recording_studio_api/apis/operations/v1"

  setup do
    @staff = RecordingStudioUser.create_user!(
      email: "api-staff-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Api",
      last_name: "Staff",
      time_zone: "UTC",
      confirm: true
    )
    Current.actor = @staff
    @workspace = Workspace.find_or_create_by!(name: "My workspace")
    @root = RecordingStudio.create_root_recording!(@workspace)
    @admin_root = RecordingStudio.create_root_recording!(AdminRoot.find_or_create_by!(name: "Admin"))
    grant!(@admin_root, @staff, :admin)
    bootstrap_owner_access!(@staff, @root) unless RecordingStudioAccessible.authorized?(
      actor: @staff, recording: @root, role: :view
    )

    Dummy::SignupTerms.ensure_live!(actor: @staff)

    @editor_token = provision_token(
      access_point: @admin_root,
      actor: @staff,
      role: :edit,
      name: "Users operations editor #{SecureRandom.hex(4)}",
      api: :operations,
      admin_root_recording: @admin_root,
      admin_root_role: :edit
    )
    @viewer_token = provision_token(
      access_point: @admin_root,
      actor: @staff,
      role: :view,
      name: "Users operations viewer #{SecureRandom.hex(4)}",
      api: :operations,
      admin_root_recording: @admin_root,
      admin_root_role: :view
    )
    @workspace_token = provision_token(
      access_point: @root,
      actor: @staff,
      role: :view,
      name: "Workspace #{SecureRandom.hex(4)}"
    )
    @public_editor_token = provision_token(
      access_point: @root,
      actor: @staff,
      role: :edit,
      name: "Workspace editor #{SecureRandom.hex(4)}"
    )
  end

  teardown do
    Current.actor = nil
  end

  test "missing token is unauthorized on operations users" do
    get "#{OPERATIONS_ROOT}/users", as: :json
    assert_response :unauthorized
  end

  test "public registry registers profile endpoints with the shared handlers" do
    registry = RecordingStudioApi.api(:public).registered_endpoint_registry
    profile_show = registry.match(path: "users/example-id/profile", http_verb: :get)
    profile_update = registry.match(path: "users/example-id/profile", http_verb: :patch)

    assert_equal RecordingStudioUser::Api::ProfileShow, profile_show.endpoint.handler
    assert_equal RecordingStudioUser::Api::ProfileUpdate, profile_update.endpoint.handler
    refute profile_show.endpoint.scopes_recording?
    refute profile_update.endpoint.scopes_recording?
  end

  test "public API has no users routes" do
    get "#{PUBLIC_ROOT}/users", headers: auth(@workspace_token), as: :json
    assert_includes [404, 422], response.status, response.body

    post "#{PUBLIC_ROOT}/users",
         headers: auth(@workspace_token),
         params: { email: "nope@example.com" },
         as: :json
    assert_includes [404, 422], response.status, response.body
  end

  test "public token is rejected on operations users" do
    get "#{OPERATIONS_ROOT}/users", headers: auth(@workspace_token), as: :json
    assert_includes [401, 403], response.status, response.body
  end

  test "workspace client without admin root cannot read users" do
    get "#{OPERATIONS_ROOT}/users", headers: auth(@workspace_token), as: :json
    assert_includes [401, 403], response.status, response.body
  end

  test "operations client without admin root is refused on show and update" do
    outsider = RecordingStudioUser.create_user!(
      email: "outsider-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Out",
      last_name: "Sider",
      time_zone: "UTC",
      confirm: true
    )
    other_root = RecordingStudio.create_root_recording!(
      AdminRoot.create!(name: "Other admin #{SecureRandom.hex(4)}")
    )
    # Operations clients are provisioned on an AdminRoot. This client's grant
    # is on the studio admin root, not the root the resolver returns.
    token = provision_token(
      access_point: @admin_root,
      actor: @staff,
      role: :view,
      name: "Users operations non-admin #{SecureRandom.hex(4)}",
      api: :operations
    )
    resolver = RecordingStudioAccessible.configuration.admin_root_resolver
    RecordingStudioAccessible.configuration.admin_root_resolver = ->(**) { other_root }

    get "#{OPERATIONS_ROOT}/users/#{outsider.id}", headers: auth(token), as: :json
    assert_response :forbidden

    patch "#{OPERATIONS_ROOT}/users/#{outsider.id}",
          headers: auth(token),
          params: { first_name: "Hijack" },
          as: :json
    assert_response :forbidden
  ensure
    RecordingStudioAccessible.configuration.admin_root_resolver = resolver if resolver
  end

  test "operations viewer can list and show but cannot write" do
    listed = RecordingStudioUser.create_user!(
      email: "listed-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Listed",
      last_name: "Person",
      time_zone: "UTC",
      confirm: true
    )

    get "#{OPERATIONS_ROOT}/users",
        headers: auth(@viewer_token),
        params: { page: 1, per_page: 50 },
        as: :json
    assert_response :success
    emails = response.parsed_body.fetch("records").map { |row| row.fetch("email") }
    assert_includes emails, listed.email
    meta = response.parsed_body.fetch("meta")
    assert_equal 1, meta.fetch("page")
    assert_equal 50, meta.fetch("per_page")
    assert_equal User.count, meta.fetch("total_count")
    refute_secret_fields response.parsed_body.fetch("records").first

    get "#{OPERATIONS_ROOT}/users/#{listed.id}", headers: auth(@viewer_token), as: :json
    assert_response :success
    assert_equal listed.email, response.parsed_body.fetch("email")
    assert_equal "Listed", response.parsed_body.fetch("first_name")
    assert_equal "password", response.parsed_body.fetch("registered_with")
    refute_secret_fields response.parsed_body

    post "#{OPERATIONS_ROOT}/users",
         headers: auth(@viewer_token),
         params: { email: "viewer-cannot-#{SecureRandom.hex(4)}@example.com" },
         as: :json
    assert_response :forbidden

    patch "#{OPERATIONS_ROOT}/users/#{listed.id}",
          headers: auth(@viewer_token),
          params: { first_name: "Hijack" },
          as: :json
    assert_response :forbidden
  end

  test "operations editor OTP create persists profile names" do
    email = "otp-create-#{SecureRandom.hex(4)}@example.com"
    assert_predicate RecordingStudioUser.config, :otp_enabled?

    payload = nil
    events = registration_completed_events do
      post "#{OPERATIONS_ROOT}/users",
           headers: auth(@editor_token),
           params: { email: email, first_name: "Nico", last_name: "New", locale: "en" },
           as: :json
      assert_response :success
      payload = response.parsed_body
    end
    assert_equal email, payload.fetch("email")
    assert_equal "Nico", payload.fetch("first_name")
    assert_equal "New", payload.fetch("last_name")
    assert_equal "en", payload.fetch("additional_profile_attributes").fetch("locale")
    assert_nil payload.fetch("confirmed_at")
    assert_equal "otp", payload.fetch("registered_with")
    refute_secret_fields payload
    assert_empty events

    user = User.find(payload.fetch("id"))
    profile = RecordingStudioUser.profile_for(user)
    assert user.registered_with_otp?
    assert_not user.confirmed?
    assert_not user.password_set?
    assert_equal "Nico", profile.first_name
    assert_equal "New", profile.last_name
    assert_equal "en", profile.additional_profile_attributes["locale"]
    assert_empty RecordingStudioTermsAndConditions::Acceptance.where(
      actor_type: user.class.name,
      actor_id: user.id
    )
  end

  test "operations editor OTP create with an invalid profile creates no user" do
    email = "otp-create-invalid-#{SecureRandom.hex(4)}@example.com"
    assert_predicate RecordingStudioUser.config, :otp_enabled?

    post "#{OPERATIONS_ROOT}/users",
         headers: auth(@editor_token),
         params: { email: email, last_name: "New" },
         as: :json

    assert_response :unprocessable_entity
    assert_nil User.find_by(email: email)
  end

  test "operations editor OTP create without names still works" do
    email = "otp-create-nameless-#{SecureRandom.hex(4)}@example.com"
    assert_predicate RecordingStudioUser.config, :otp_enabled?

    payload = nil
    events = registration_completed_events do
      post "#{OPERATIONS_ROOT}/users",
           headers: auth(@editor_token),
           params: { email: email },
           as: :json
      assert_response :success
      payload = response.parsed_body
    end
    assert_equal email, payload.fetch("email")
    assert_nil payload.fetch("first_name")
    assert_nil payload.fetch("last_name")
    assert_nil payload.fetch("confirmed_at")
    assert_equal "otp", payload.fetch("registered_with")
    refute_secret_fields payload
    assert_empty events

    user = User.find(payload.fetch("id"))
    assert user.registered_with_otp?
    assert_not user.confirmed?
    assert_not user.password_set?
    assert_nil RecordingStudioUser.profile_for(user)
    assert_empty RecordingStudioTermsAndConditions::Acceptance.where(
      actor_type: user.class.name,
      actor_id: user.id
    )
  end

  test "operations editor rejects a missing password when one-time codes are off" do
    email = "needs-password-#{SecureRandom.hex(4)}@example.com"
    original = RecordingStudioUser.config.otp_enabled
    RecordingStudioUser.config.otp_enabled = false

    post "#{OPERATIONS_ROOT}/users",
         headers: auth(@editor_token),
         params: { email: email, first_name: "Nico" },
         as: :json

    assert_response :unprocessable_entity
    assert_match(/password is required/, response.parsed_body.dig("error", "message"))
    assert_nil User.find_by(email: email)
  ensure
    RecordingStudioUser.config.otp_enabled = original
  end

  test "operations editor patches profile fields but rejects email changes" do
    email = "password-#{SecureRandom.hex(4)}@example.com"

    created = nil
    events = registration_completed_events do
      post "#{OPERATIONS_ROOT}/users",
           headers: auth(@editor_token),
           params: {
             email: email,
             password: "Password123!",
             first_name: "Pat",
             last_name: "Chable",
             time_zone: "UTC"
           },
           as: :json
      assert_response :success
      created = response.parsed_body
    end
    user_id = created.fetch("id")
    user = User.find(user_id)
    assert_equal "password", user.registered_with
    assert user.confirmed?
    assert user.password_set?
    assert RecordingStudioUser.profile_for(user).present?
    assert_empty events

    patch "#{OPERATIONS_ROOT}/users/#{user_id}",
          headers: auth(@editor_token),
          params: { first_name: "Patricia", time_zone: "Eastern Time (US & Canada)" },
          as: :json
    assert_response :success
    updated = response.parsed_body
    assert_equal email, updated.fetch("email")
    assert_equal "Patricia", updated.fetch("first_name")
    assert_equal "Eastern Time (US & Canada)", updated.fetch("time_zone")

    user.reload
    assert_equal email, user.email
    assert_nil user.unconfirmed_email
    assert_equal "Patricia", RecordingStudioUser.profile_for(user).first_name

    original_updated_at = user.updated_at
    travel 1.minute do
      patch "#{OPERATIONS_ROOT}/users/#{user_id}",
            headers: auth(@editor_token),
            params: { last_name: "Updated" },
            as: :json
      assert_response :success
      payload_updated_at = response.parsed_body.fetch("updated_at")
      payload_time = payload_updated_at.is_a?(String) ? Time.iso8601(payload_updated_at) : payload_updated_at
      assert_operator payload_time, :>, original_updated_at
      assert_operator user.reload.updated_at, :>, original_updated_at
      assert_equal "Updated", response.parsed_body.fetch("last_name")
    end

    patch "#{OPERATIONS_ROOT}/users/#{user_id}",
          headers: auth(@editor_token),
          params: { email: "reconfirm-#{SecureRandom.hex(4)}@example.com" },
          as: :json
    assert_response :unprocessable_entity
    assert_match(/email cannot be changed/, response.parsed_body.dig("error", "message"))
  end

  test "operations editor rejects unknown fields on create and update and still accepts declared fields" do
    email = "known-fields-#{SecureRandom.hex(4)}@example.com"

    post "#{OPERATIONS_ROOT}/users",
         headers: auth(@editor_token),
         params: {
           email: email,
           password: "Password123!",
           first_name: "Ada",
           locale: "fr",
           not_a_real_field: "boom"
         },
         as: :json
    assert_response :unprocessable_entity
    assert_unknown_parameter_error(response.parsed_body, "not_a_real_field")
    assert_nil User.find_by(email: email)

    post "#{OPERATIONS_ROOT}/users",
         headers: auth(@editor_token),
         params: {
           email: email,
           password: "Password123!",
           first_name: "Ada",
           locale: "fr"
         },
         as: :json
    assert_response :success
    created = response.parsed_body
    user_id = created.fetch("id")
    assert_equal "Ada", created.fetch("first_name")
    assert_equal "fr", created.fetch("additional_profile_attributes").fetch("locale")

    patch "#{OPERATIONS_ROOT}/users/#{user_id}",
          headers: auth(@editor_token),
          params: { first_name: "Ada", locale: "en", not_a_real_field: "boom" },
          as: :json
    assert_response :unprocessable_entity
    assert_unknown_parameter_error(response.parsed_body, "not_a_real_field")
    assert_equal "Ada", User.find(user_id).then { |user| RecordingStudioUser.profile_for(user).first_name }

    patch "#{OPERATIONS_ROOT}/users/#{user_id}",
          headers: auth(@editor_token),
          params: { first_name: "Grace", locale: "en" },
          as: :json
    assert_response :success
    updated = response.parsed_body
    assert_equal "Grace", updated.fetch("first_name")
    assert_equal "en", updated.fetch("additional_profile_attributes").fetch("locale")
  end

  test "operations list uses offset paging in created_at desc order" do
    stamp = Time.utc(2026, 10, 8, 15, 0, 0)
    3.times do |index|
      RecordingStudioUser.create_user!(
        email: "page-#{index}-#{SecureRandom.hex(4)}@example.com",
        password: "Password123!",
        first_name: "Page#{index}",
        last_name: "User",
        time_zone: "UTC",
        confirm: true
      ).update_columns(created_at: stamp + index.seconds, updated_at: stamp + index.seconds)
    end
    total = User.count

    get "#{OPERATIONS_ROOT}/users",
        headers: auth(@viewer_token),
        params: { page: 1, per_page: 2 },
        as: :json
    assert_response :success
    first = response.parsed_body
    assert_equal 2, first.fetch("records").length
    assert_equal(
      { "page" => 1, "per_page" => 2, "total_count" => total, "total_pages" => (total.to_f / 2).ceil },
      first.fetch("meta")
    )
    refute first.fetch("meta").key?("q")
    refute first.fetch("meta").key?("pagination_token")
    refute first.fetch("meta").key?("next_pagination_token")

    get "#{OPERATIONS_ROOT}/users",
        headers: auth(@viewer_token),
        params: { page: 2, per_page: 2 },
        as: :json
    assert_response :success
    second_ids = response.parsed_body.fetch("records").map { |row| row.fetch("id") }
    first_ids = first.fetch("records").map { |row| row.fetch("id") }
    assert_empty first_ids & second_ids
  end

  test "operations registry matches POST and PATCH users by verb" do
    registry = RecordingStudioApi.api(:operations).registered_endpoint_registry

    post_match = registry.match(path: "users", http_verb: :post)
    patch_match = registry.match(path: "users/example-id", http_verb: :patch)
    get_match = registry.match(path: "users", http_verb: :get)
    path_only = registry.match_path("users")

    assert_equal RecordingStudioUser::Api::Create, post_match.endpoint.handler
    assert_equal RecordingStudioUser::Api::Update, patch_match.endpoint.handler
    assert_equal RecordingStudioUser::Api::Index, get_match.endpoint.handler
    assert_equal :get, path_only.endpoint.http_verb

    show_match = registry.match(path: "users/example-id", http_verb: :get)
    assert_equal RecordingStudioUser::Api::Show, show_match.endpoint.handler
    refute show_match.endpoint.scopes_recording?
    refute patch_match.endpoint.scopes_recording?
    refute get_match.endpoint.scopes_recording?
    refute post_match.endpoint.scopes_recording?

    profile_show = registry.match(path: "users/example-id/profile", http_verb: :get)
    profile_update = registry.match(path: "users/example-id/profile", http_verb: :patch)
    assert_equal RecordingStudioUser::Api::ProfileShow, profile_show.endpoint.handler
    assert_equal RecordingStudioUser::Api::ProfileUpdate, profile_update.endpoint.handler
    refute profile_show.endpoint.scopes_recording?
    refute profile_update.endpoint.scopes_recording?
  end

  test "operations profile show returns name email and avatar" do
    listed = RecordingStudioUser.create_user!(
      email: "profile-show-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Listed",
      last_name: "Person",
      time_zone: "UTC",
      confirm: true
    )

    get "#{OPERATIONS_ROOT}/users/#{listed.id}/profile", headers: auth(@viewer_token), as: :json
    assert_response :success
    payload = response.parsed_body
    assert_equal "Listed", payload.fetch("first_name")
    assert_equal "Person", payload.fetch("last_name")
    assert_equal listed.email, payload.fetch("email")
    assert_nil payload.fetch("avatar")
    refute payload.key?("time_zone")
    refute payload.key?("registered_with")
    refute payload.key?("location")
    refute_secret_fields payload

    get "#{OPERATIONS_ROOT}/users/#{listed.id}", headers: auth(@viewer_token), as: :json
    assert_response :success
    user_payload = response.parsed_body
    assert_equal listed.email, user_payload.fetch("email")
    assert_equal "password", user_payload.fetch("registered_with")
    assert_equal "UTC", user_payload.fetch("time_zone")
    refute user_payload.key?("avatar")

    attach_profile_photo!(listed, filename: "api-avatar.png")

    get "#{OPERATIONS_ROOT}/users/#{listed.id}/profile", headers: auth(@viewer_token), as: :json
    assert_response :success
    with_photo = response.parsed_body
    avatar = with_photo.fetch("avatar")
    image = RecordingStudioUser.profile_image_recording_for(listed)
    assert_equal image.id, avatar.fetch("id")
    assert avatar.key?("kind")
    assert avatar.key?("name")
    assert avatar.fetch("urls").key?("file")
    refute with_photo.key?("location")

    get "#{OPERATIONS_ROOT}/users/#{listed.id}", headers: auth(@viewer_token), as: :json
    assert_response :success
    refute response.parsed_body.key?("avatar")
  end

  test "operations profile update changes names and rejects email" do
    email = "profile-update-#{SecureRandom.hex(4)}@example.com"
    post "#{OPERATIONS_ROOT}/users",
         headers: auth(@editor_token),
         params: {
           email: email,
           password: "Password123!",
           first_name: "Pat",
           last_name: "Chable",
           time_zone: "UTC"
         },
         as: :json
    assert_response :success
    user_id = response.parsed_body.fetch("id")

    patch "#{OPERATIONS_ROOT}/users/#{user_id}/profile",
          headers: auth(@editor_token),
          params: { first_name: "Patricia", last_name: "Updated" },
          as: :json
    assert_response :success
    profile = response.parsed_body
    assert_equal "Patricia", profile.fetch("first_name")
    assert_equal "Updated", profile.fetch("last_name")
    assert_equal email, profile.fetch("email")
    refute profile.key?("time_zone")
    refute profile.key?("location")

    user = User.find(user_id)
    recorded = RecordingStudioUser.profile_for(user)
    assert_equal "Patricia", recorded.first_name
    assert_equal "Updated", recorded.last_name
    assert_equal "UTC", recorded.time_zone
    assert_equal email, user.email

    get "#{OPERATIONS_ROOT}/users/#{user_id}", headers: auth(@editor_token), as: :json
    assert_response :success
    shown = response.parsed_body
    assert_equal "Patricia", shown.fetch("first_name")
    assert_equal "UTC", shown.fetch("time_zone")
    refute shown.key?("avatar")

    patch "#{OPERATIONS_ROOT}/users/#{user_id}/profile",
          headers: auth(@editor_token),
          params: { email: "reconfirm-#{SecureRandom.hex(4)}@example.com" },
          as: :json
    assert_response :unprocessable_entity
    assert_match(/email cannot be changed/, response.parsed_body.dig("error", "message"))
    assert_equal email, User.find(user_id).email

    patch "#{OPERATIONS_ROOT}/users/#{user_id}/profile",
          headers: auth(@editor_token),
          params: { first_name: "Patricia", time_zone: "Eastern Time (US & Canada)" },
          as: :json
    assert_response :unprocessable_entity
    assert_unknown_parameter_error(response.parsed_body, "time_zone")
    assert_equal "UTC", RecordingStudioUser.profile_for(User.find(user_id)).time_zone

    patch "#{OPERATIONS_ROOT}/users/#{user_id}",
          headers: auth(@editor_token),
          params: { last_name: "StillWorks", time_zone: "Eastern Time (US & Canada)" },
          as: :json
    assert_response :success
    updated_user = response.parsed_body
    assert_equal "StillWorks", updated_user.fetch("last_name")
    assert_equal "Eastern Time (US & Canada)", updated_user.fetch("time_zone")
    refute updated_user.key?("avatar")

    patch "#{OPERATIONS_ROOT}/users/#{user_id}/profile",
          headers: auth(@viewer_token),
          params: { first_name: "Hijack" },
          as: :json
    assert_response :forbidden
  end

  test "public caller can read and update only their own profile" do
    other = RecordingStudioUser.create_user!(
      email: "public-other-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Other",
      last_name: "Person",
      time_zone: "UTC",
      confirm: true
    )

    get "#{PUBLIC_ROOT}/users/#{@staff.id}/profile", headers: auth(@workspace_token), as: :json
    assert_response :success
    payload = response.parsed_body
    assert_equal "Api", payload.fetch("first_name")
    assert_equal "Staff", payload.fetch("last_name")
    assert_equal @staff.email, payload.fetch("email")
    refute payload.key?("location")

    get "#{PUBLIC_ROOT}/users/#{other.id}/profile", headers: auth(@workspace_token), as: :json
    assert_response :forbidden

    patch "#{PUBLIC_ROOT}/users/#{@staff.id}/profile",
          headers: auth(@public_editor_token),
          params: { first_name: "Public", last_name: "Self" },
          as: :json
    assert_response :success
    assert_equal "Public", response.parsed_body.fetch("first_name")
    assert_equal "Self", response.parsed_body.fetch("last_name")
    refute response.parsed_body.key?("location")
    assert_equal "Public", RecordingStudioUser.profile_for(@staff.reload).first_name

    patch "#{PUBLIC_ROOT}/users/#{other.id}/profile",
          headers: auth(@public_editor_token),
          params: { first_name: "Hijack" },
          as: :json
    assert_response :forbidden
    assert_equal "Other", RecordingStudioUser.profile_for(other).first_name

    patch "#{PUBLIC_ROOT}/users/#{@staff.id}/profile",
          headers: auth(@public_editor_token),
          params: { email: "stolen-#{SecureRandom.hex(4)}@example.com" },
          as: :json
    assert_response :unprocessable_entity
    assert_match(/email cannot be changed/, response.parsed_body.dig("error", "message"))
  end

  test "metrics_for User is empty and the users list stays custom" do
    listed = RecordingStudioUser.create_user!(
      email: "shape-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Shape",
      last_name: "Check",
      time_zone: "UTC",
      confirm: true
    )

    assert_empty RecordingStudioApi.metrics_for("User", api: :operations)
    refute_includes RecordingStudioApi.api(:operations).recordable_registry.to_h.keys, "User"

    get "#{OPERATIONS_ROOT}/users",
        headers: auth(@viewer_token),
        params: { page: 1, per_page: 50 },
        as: :json
    assert_response :success
    body = response.parsed_body
    assert_equal %w[records meta], body.keys
    assert_includes body.fetch("records").map { |row| row.fetch("email") }, listed.email
    assert_equal User.count, body.fetch("meta").fetch("total_count")

    get "#{OPERATIONS_ROOT}/users/metrics", headers: auth(@viewer_token), as: :json
    assert_includes [404, 422], response.status, response.body
    refute_equal "users.total", response.parsed_body.dig("metrics", 0, "name")
  end

  test "delete is not registered on operations users" do
    user = RecordingStudioUser.create_user!(
      email: "keep-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Keep",
      last_name: "Me",
      time_zone: "UTC",
      confirm: true
    )

    delete "#{OPERATIONS_ROOT}/users/#{user.id}", headers: auth(@editor_token), as: :json
    assert_response :method_not_allowed
    assert_match(/DELETE is not allowed/, response.parsed_body.dig("error", "message"))
    assert User.exists?(user.id)
  end

  test "public profile hides a private number and operations users still return it" do
    RecordingStudioUser.record_profile!(
      @staff,
      first_name: "Api",
      last_name: "Staff",
      time_zone: "UTC",
      phone_country: "AU",
      phone_number: "0412 345 678",
      show_phone_number: false
    )

    get "#{PUBLIC_ROOT}/users/#{@staff.id}/profile", headers: auth(@workspace_token), as: :json
    assert_response :success
    hidden = response.parsed_body
    assert_equal false, hidden.fetch("show_phone_number")
    refute hidden.key?("phone_number")
    refute hidden.key?("phone_country")

    get "#{OPERATIONS_ROOT}/users/#{@staff.id}/profile", headers: auth(@viewer_token), as: :json
    assert_response :success
    assert_equal false, response.parsed_body.fetch("show_phone_number")
    refute response.parsed_body.key?("phone_number")

    get "#{OPERATIONS_ROOT}/users/#{@staff.id}", headers: auth(@viewer_token), as: :json
    assert_response :success
    admin = response.parsed_body
    assert_equal "+61412345678", admin.fetch("phone_number")
    assert_equal "AU", admin.fetch("phone_country")
    assert_equal false, admin.fetch("show_phone_number")

    patch "#{PUBLIC_ROOT}/users/#{@staff.id}/profile",
          headers: auth(@public_editor_token),
          params: { phone_country: "US", phone_number: "(415) 555-2671", show_phone_number: true },
          as: :json
    assert_response :success
    shown = response.parsed_body
    assert_equal "+14155552671", shown.fetch("phone_number")
    assert_equal "US", shown.fetch("phone_country")
    assert_equal true, shown.fetch("show_phone_number")
    assert_equal "+14155552671", RecordingStudioUser.public_phone_for(@staff.reload)

    patch "#{PUBLIC_ROOT}/users/#{@staff.id}/profile",
          headers: auth(@public_editor_token),
          params: { phone_number: "12", phone_country: "US" },
          as: :json
    assert_response :unprocessable_entity
    assert_equal "+14155552671", RecordingStudioUser.profile_for(@staff).phone_number

    patch "#{PUBLIC_ROOT}/users/#{@staff.id}/profile",
          headers: auth(@public_editor_token),
          params: { phone_number: "" },
          as: :json
    assert_response :success
    cleared = RecordingStudioUser.profile_for(@staff)
    assert_nil cleared.phone_number
    assert_nil cleared.phone_country
    assert cleared.show_phone_number?
    refute response.parsed_body.key?("phone_number")
  end

  test "profile phone writes are ignored while the feature is disabled" do
    previous = RecordingStudioUser.config.profile_phone_enabled
    RecordingStudioUser.record_profile!(
      @staff,
      first_name: "Api",
      last_name: "Staff",
      time_zone: "UTC",
      phone_country: "AU",
      phone_number: "+61412345678",
      show_phone_number: true
    )
    RecordingStudioUser.config.profile_phone_enabled = false

    get "#{PUBLIC_ROOT}/users/#{@staff.id}/profile", headers: auth(@workspace_token), as: :json
    assert_response :success
    refute response.parsed_body.key?("phone_number")
    refute response.parsed_body.key?("show_phone_number")

    get "#{OPERATIONS_ROOT}/users/#{@staff.id}", headers: auth(@viewer_token), as: :json
    assert_response :success
    refute response.parsed_body.key?("phone_number")

    patch "#{PUBLIC_ROOT}/users/#{@staff.id}/profile",
          headers: auth(@public_editor_token),
          params: { phone_country: "US", phone_number: "(415) 555-2671", show_phone_number: false },
          as: :json
    assert_response :success
    kept = RecordingStudioUser.profile_for(@staff)
    assert_equal "+61412345678", kept.phone_number
    assert_equal "AU", kept.phone_country
    assert kept.show_phone_number?
  ensure
    RecordingStudioUser.config.profile_phone_enabled = previous
  end

  private

  def assert_unknown_parameter_error(payload, field)
    error = payload.fetch("error")
    combined = [error["message"], *Array(error["details"])].join(" ")
    assert_match(/Unknown parameters/, combined)
    assert_match(/#{Regexp.escape(field)}/, combined)
  end

  def refute_secret_fields(payload)
    %w[
      encrypted_password password password_confirmation reset_password_token
      confirmation_token unlock_token otp_secret encrypted_otp_secret
    ].each do |key|
      refute payload.key?(key), "payload leaked #{key}"
    end
  end

  def auth(token)
    { "Authorization" => "Bearer #{token}", "Accept" => "application/json" }
  end

  def registration_completed_events
    events = []
    subscriber = ActiveSupport::Notifications.subscribe(
      RecordingStudioUser::RegistrationCompleted::EVENT
    ) do |_name, _start, _finish, _id, payload|
      events << payload
    end
    yield
    events
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
  end

  def provision_token(access_point:, actor:, role:, name:, api: :public, admin_root_recording: nil, admin_root_role: :edit)
    original = RecordingStudioAccessible.configuration.access_management_authorizer
    RecordingStudioAccessible.configuration.access_management_authorizer = ->(**) { true }
    result = RecordingStudioApi::Services::ProvisionApiClient.call(
      access_point_recording: access_point,
      manager_actor: actor,
      role: role,
      name: name,
      api: api
    )
    raise result.error unless result.success?

    payload = result.value
    grant!(admin_root_recording, payload.fetch(:api_client), admin_root_role) if admin_root_recording

    token_result = RecordingStudioApi::Services::IssueOauthAccessToken.call(
      grant_type: "client_credentials",
      client_id: payload.fetch(:credential).oauth_client_id,
      client_secret: payload.fetch(:token),
      api: api
    )
    raise token_result.error unless token_result.success?

    token_result.value.fetch(:access_token)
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
