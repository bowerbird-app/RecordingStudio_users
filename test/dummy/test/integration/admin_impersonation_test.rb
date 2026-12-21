# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class AdminImpersonationTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @admin = create_user("impersonation-admin-#{SecureRandom.hex(4)}@example.com")
    @target = create_user("impersonation-target-#{SecureRandom.hex(4)}@example.com")
    @admin_root = AdminRoot.find_or_create_by!(name: "Admin")
    @admin_recording = RecordingStudio.create_root_recording!(@admin_root)
    @events = []
    accept_pending_live_terms!(@admin)
    accept_pending_live_terms!(@target)
  end

  teardown do
    RecordingStudioUser.config.impersonation_enabled = true
    RecordingStudioUser.config.after_impersonate_path = "/"
    RecordingStudioUser.config.after_stop_impersonating_path = nil
    RecordingStudioUser.config.on_impersonation_start = nil
    RecordingStudioUser.config.on_impersonation_stop = nil
  end

  test "site admin in admin root starts and stops impersonation" do
    sign_in @admin
    bootstrap_owner_access!(@admin, @admin_recording)
    remember_hooks

    post recording_studio_users.admin_impersonation_path(@target.id)

    assert_response :redirect
    assert_equal "/", URI.parse(response.location).path
    refute_includes URI.parse(response.location).path, "/admin"
    assert_equal @target.id.to_s, session[:impersonated_user_id].to_s
    assert_equal [@admin.id, @target.id, "RecordingStudioUser::Admin::ImpersonationsController"], @events.first

    follow_redirect!

    assert_response :success
    assert_select "#recording-studio-user-impersonation-banner", text: /#{Regexp.escape(@target.email)}/
    assert_select "button", text: "Stop impersonating"

    delete recording_studio_users.impersonation_path

    assert_redirected_to "/admin/screens/recording_studio_users"
    assert_nil session[:impersonated_user_id]
    assert_equal [@admin.id, @target.id, "RecordingStudioUser::Admin::ImpersonationsController"], @events.last

    follow_redirect!

    assert_response :success
    get "/"
    assert_select "#recording-studio-user-impersonation-banner", count: 0
  end

  test "signing out clears impersonation" do
    sign_in @admin
    bootstrap_owner_access!(@admin, @admin_recording)
    post recording_studio_users.admin_impersonation_path(@target.id)
    assert_equal @target.id.to_s, session[:impersonated_user_id].to_s

    delete "/users/sign_out"

    assert_nil session[:impersonated_user_id]

    sign_in @admin
    get "/"

    assert_response :success
    assert_select "#recording-studio-user-impersonation-banner", count: 0
  end

  test "start is denied when impersonation is disabled" do
    sign_in @admin
    bootstrap_owner_access!(@admin, @admin_recording)
    RecordingStudioUser.config.impersonation_enabled = false

    post recording_studio_users.admin_impersonation_path(@target.id)

    assert_response :not_found
    assert_nil session[:impersonated_user_id]
  end

  test "start is denied when nobody is signed in" do
    post recording_studio_users.admin_impersonation_path(@target.id)

    assert_response :redirect
    assert_match %r{/sign_in}, response.location
    assert_nil session[:impersonated_user_id]
  end

  test "start is denied for a signed-in person who is not a site admin" do
    sign_in @target

    post recording_studio_users.admin_impersonation_path(@admin.id)

    assert_response :forbidden
    assert_nil session[:impersonated_user_id]
  end

  test "start is denied when the site admin is outside admin root" do
    sign_in @admin
    bootstrap_owner_access!(@admin, @admin_recording)
    workspace = Workspace.create!(name: "Impersonation Workspace")
    workspace_recording = RecordingStudio.create_root_recording!(workspace)
    bootstrap_owner_access!(@admin, workspace_recording)
    switch_to(workspace_recording)

    post recording_studio_users.admin_impersonation_path(@target.id)

    assert_response :forbidden
    assert_nil session[:impersonated_user_id]
  end

  test "start rejects self impersonation and a second impersonation" do
    sign_in @admin
    bootstrap_owner_access!(@admin, @admin_recording)
    other = create_user("impersonation-other-#{SecureRandom.hex(4)}@example.com")

    post recording_studio_users.admin_impersonation_path(@admin.id)

    assert_response :forbidden
    assert_nil session[:impersonated_user_id]

    post recording_studio_users.admin_impersonation_path(@target.id)
    assert_response :redirect

    post recording_studio_users.admin_impersonation_path(other.id)

    assert_response :forbidden
    assert_equal @target.id.to_s, session[:impersonated_user_id].to_s
  end

  test "a redirect outside this host does not start or stop impersonation" do
    sign_in @admin
    bootstrap_owner_access!(@admin, @admin_recording)
    RecordingStudioUser.config.after_impersonate_path = ->(*) { "https://evil.example/phish" }

    post recording_studio_users.admin_impersonation_path(@target.id)

    assert_response :unprocessable_entity
    assert_nil session[:impersonated_user_id]

    RecordingStudioUser.config.after_impersonate_path = "/"
    post recording_studio_users.admin_impersonation_path(@target.id)
    RecordingStudioUser.config.after_stop_impersonating_path = ->(*) { "https://evil.example/back" }

    delete recording_studio_users.impersonation_path

    assert_response :unprocessable_entity
    assert_equal @target.id.to_s, session[:impersonated_user_id].to_s
  end

  test "stop is denied when nobody is being impersonated" do
    sign_in @admin
    bootstrap_owner_access!(@admin, @admin_recording)

    delete recording_studio_users.impersonation_path

    assert_response :not_found
  end

  test "users search matches email and name without regard to case" do
    sign_in @admin
    bootstrap_owner_access!(@admin, @admin_recording)
    token = SecureRandom.hex(4)
    email_match = create_user("Find.#{token}@example.com")
    named = create_user("named-#{token}@example.com")
    RecordingStudioUser.record_profile!(named, first_name: "Ada", last_name: "Lovelace#{token}")
    missed = create_user("missed-#{token}@example.com")

    get "/admin/screens/recording_studio_users"
    assert_equal :inline, RecordingStudioUser::Admin::UsersScreen.filter_presentation
    assert_select "input[name='search']"
    refute_includes response.body, 'id="screen-filters-modal"'

    get "/admin/screens/recording_studio_users/table", params: { search: "find.#{token}" }

    assert_response :success
    assert_includes response.body, email_match.email
    refute_includes response.body, missed.email

    get "/admin/screens/recording_studio_users/table", params: { search: "lovelace#{token}" }

    assert_response :success
    assert_includes response.body, named.email
    refute_includes response.body, missed.email

    get "/admin/screens/recording_studio_users/table", params: { search: "   " }

    assert_response :success
    assert_includes response.body, email_match.email
    assert_includes response.body, named.email

    get "/admin/screens/recording_studio_users/table", params: { search: "o'brien" }

    assert_response :success
  end

  test "impersonate is shown for other people and hidden for self, when disabled, and for a non admin" do
    sign_in @admin
    bootstrap_owner_access!(@admin, @admin_recording)

    get "/admin/screens/recording_studio_users/table"

    assert_response :success
    assert_includes response.body, recording_studio_users.admin_impersonation_path(@target.id)
    refute_includes response.body, recording_studio_users.admin_impersonation_path(@admin.id)
    assert_includes response.body, "Impersonate"
    assert_includes response.body, "View the app as this person?"

    RecordingStudioUser.config.impersonation_enabled = false
    get "/admin/screens/recording_studio_users/table"

    assert_response :success
    refute_includes response.body, "Impersonate"

    sign_in @target
    get "/admin/screens/recording_studio_users/table"

    assert_response :forbidden
    refute_includes response.body, "Impersonate"
  end

  test "start authorizes the signed-in admin rather than the person being viewed" do
    source = File.read(
      RecordingStudioUser::Engine.root.join("app/controllers/recording_studio_user/admin/impersonations_controller.rb")
    )

    assert_includes source, "current_actor: true_user"
    refute_includes source, "current_actor: current_user"
  end

  private

  def remember_hooks
    RecordingStudioUser.config.on_impersonation_start = lambda { |true_user:, impersonated_user:, controller:|
      @events << [true_user.id, impersonated_user.id, controller.class.name]
    }
    RecordingStudioUser.config.on_impersonation_stop = lambda { |true_user:, impersonated_user:, controller:|
      @events << [true_user.id, impersonated_user.id, controller.class.name]
    }
  end

  def switch_to(root_recording)
    patch "/recording_studio_root_switchable/v1/root_switch", params: {
      scope: "roots",
      root_switch: {
        root_recording_id: root_recording.id,
        return_to: "/"
      }
    }

    assert_redirected_to "/"
  end

  def create_user(email)
    user = User.new(
      email: email,
      password: "Password123!",
      password_confirmation: "Password123!",
      registered_with: "password"
    )
    user.skip_confirmation! if user.respond_to?(:skip_confirmation!)
    user.save!
    user
  end
end
