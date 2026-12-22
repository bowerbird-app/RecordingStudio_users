# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"
require "active_job/test_helper"

class NewUserRegistrationNotificationTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  include ActiveJob::TestHelper
  include AccessGrantTestHelper

  TYPE = "new_user_registration"
  ALLOWED_CADENCES = %i[individual daily every_other_day weekly biweekly monthly].freeze

  setup do
    ActionMailer::Base.deliveries.clear
    Rails.cache.clear
    @owner = create_user("reg-owner")
    @staff = create_user("reg-staff")
    @member = create_user("reg-member")
    @admin_root_recordable = AdminRoot.find_or_create_by!(name: "Admin")
    @admin_root = RecordingStudio.create_root_recording!(@admin_root_recordable)
    bootstrap_owner_access!(@owner, @admin_root)
    grant = RecordingStudioAccessible.grant_access(
      recording: @admin_root,
      actor: @staff,
      role: :view,
      manager_actor: @owner
    )
    assert grant.success?, grant.error.to_s
    RecordingStudioUser::RegistrationNotifications.register!
  end

  test "registers the admin new user registration type" do
    type = RecordingStudioNotifications.notification_types.fetch(:new_user_registration)

    assert_equal :admin, type.audience
    assert_equal :optional_root, type.scope
    assert_equal :system, type.category
    assert_equal :individual, type.default_cadence
    assert_nil type.required_cadence
    assert_equal ALLOWED_CADENCES, type.allowed_cadences
    assert_empty type.required_channels
    assert_includes type.available_channels, :in_app
    assert_includes type.available_channels, :email
    assert_includes type.available_channels, :push
    assert_nil type.visible_to
    assert_equal "recording_studio_user.notifications.new_user_registration.label", type.label_key
    assert_equal "recording_studio_user.notifications.new_user_registration.description", type.description_key
    assert_equal "recording_studio_user.notifications.new_user_registration.title", type.title_key
    assert_equal "recording_studio_user.notifications.new_user_registration.body", type.body_key
    assert_equal "recording_studio_user.notifications.new_user_registration.trigger", type.trigger_key
    assert_equal [:user], type.params
    assert_equal({ user: "Alex Rivera" }, type.sample_params)
    assert_equal "New registration", I18n.t(type.label_key)
    assert_equal "Notifies admins when a new user registers.", I18n.t(type.description_key)
    assert_equal "%{user} registered.", I18n.t(type.body_key)
  end

  test "notify_admin delivers to AdminRoot viewers with the users screen path" do
    newbie = create_user("reg-direct", first_name: "Alex", last_name: "Rivera")
    url = RecordingStudioAdmin.screen_path("recording_studio_users")

    perform_enqueued_jobs do
      RecordingStudioNotifications.notify_admin(
        notification_type: :new_user_registration,
        idempotency_key: "new-user-registration/#{newbie.id}",
        params: { user: RecordingStudioUser.display_name_for(newbie) },
        actor: newbie,
        url: url
      )
    end

    recipients = registration_notifications.map(&:recipient)
    assert_includes recipients, @owner
    assert_includes recipients, @staff
    refute_includes recipients, @member
    notification = registration_notifications.find_by!(recipient: @staff)
    assert_equal url, notification.url
    assert_equal "/admin/screens/recording_studio_users", url
    assert_equal @admin_root.id, notification.root_recording_id
    assert_equal "Alex Rivera registered.", notification.body
  end

  test "password signup notifies AdminRoot viewers once" do
    email = "reg-signup-#{SecureRandom.hex(4)}@example.com"

    perform_enqueued_jobs do
      post user_registration_path, params: {
        user: { email: email, password: "Password123!", password_confirmation: "Password123!" }
      }
      code = RecordingStudioUser.otp_message(session[:otp_challenge_id]).fetch(:body).delete("-")[/\d{6}/]
      post verify_user_registration_path, params: { code: code }
    end

    user = User.find_by!(email: email)
    assert user.confirmed?
    recipients = registration_notifications.map(&:recipient)
    assert_includes recipients, @staff
    refute_includes recipients, @member
    assert_equal 1, registration_notifications.where(recipient: @staff).count
    notification = registration_notifications.find_by!(recipient: @staff)
    assert_equal RecordingStudioAdmin.screen_path("recording_studio_users"), notification.url
    assert_equal "#{RecordingStudioUser.display_name_for(user)} registered.", notification.body

    perform_enqueued_jobs do
      RecordingStudioUser::RegistrationCompleted.emit!(user_id: user.id, method: :password)
    end

    assert_equal 1, registration_notifications.where(recipient: @staff).count
  end

  test "admin settings list the new registration type" do
    sign_in @staff
    accept_pending_live_terms!(@staff)

    get "/notifications/settings"

    assert_response :success
    assert_includes response.body, "New registration"

    get "/notifications/settings/new_user_registration/edit"

    assert_response :success
    assert_includes response.body, "Notifies admins when a new user registers."
  end

  test "member settings hide the new registration type" do
    sign_in @member
    accept_pending_live_terms!(@member)

    get "/notifications/settings"

    assert_response :success
    refute_includes response.body, "New registration"
  end

  test "users admin screen widgets render after Admin 2.34" do
    sign_in @owner
    accept_pending_live_terms!(@owner)

    get "/admin/screens/recording_studio_users"
    assert_response :success

    get "/admin/screens/recording_studio_users/widgets/widgets.users.total"
    assert_response :success
  end

  test "user update does not emit a registration notification" do
    sign_in @member
    accept_pending_live_terms!(@member)

    assert_no_difference -> { registration_notifications.count } do
      perform_enqueued_jobs do
        patch recording_studio_users.profile_path, params: {
          user: { first_name: "Updated", last_name: "Member", time_zone: "UTC" }
        }
      end
    end

    assert_redirected_to recording_studio_users.profile_path
  end

  test "missing AdminRoot is a no-op" do
    original = RecordingStudioNotifications.configuration.admin_root_resolver
    RecordingStudioNotifications.configuration.admin_root_resolver = -> {}
    newbie = create_user("reg-no-root")

    assert_no_difference -> { registration_notifications.count } do
      perform_enqueued_jobs do
        RecordingStudioUser::RegistrationNotifications.notify!(user_id: newbie.id)
      end
    end
  ensure
    RecordingStudioNotifications.configuration.admin_root_resolver = original
  end

  test "notification failure does not break registration completion" do
    newbie = create_user("reg-boom")
    original = RecordingStudioNotifications.method(:notify_admin)
    RecordingStudioNotifications.define_singleton_method(:notify_admin) do |**|
      raise StandardError, "notify failed"
    end

    assert_nothing_raised do
      RecordingStudioUser::RegistrationCompleted.emit!(user_id: newbie.id, method: :password)
    end

    assert User.exists?(newbie.id)
  ensure
    RecordingStudioNotifications.define_singleton_method(:notify_admin, original) if original
  end

  private

  def registration_notifications
    RecordingStudioNotifications::Notification.where(notification_type: TYPE)
  end

  def create_user(label, first_name: "Reg", last_name: "User")
    RecordingStudioUser.create_user!(
      email: "#{label}-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      password_confirmation: "Password123!",
      first_name: first_name,
      last_name: last_name,
      time_zone: "UTC",
      confirm: true
    )
  end
end
