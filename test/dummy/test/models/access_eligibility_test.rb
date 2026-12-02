# frozen_string_literal: true

require "test_helper"

class AccessEligibilityTest < ActiveSupport::TestCase
  PASSWORD = "Password123!"

  test "a confirmed user is eligible and any other actor is eligible" do
    confirmed = create_user("eligible", confirm: true)
    unconfirmed = create_user("waiting", confirm: false)
    identity = confirmed.identities.create!(
      provider: "google_oauth2",
      uid: SecureRandom.hex(4),
      email: confirmed.email
    )

    assert_equal true, RecordingStudioUser.access_eligible?(confirmed)
    assert_equal true, RecordingStudioAccessible.access_actor_eligible?(confirmed)
    assert_equal false, RecordingStudioUser.access_eligible?(unconfirmed)
    assert_equal false, RecordingStudioAccessible.access_actor_eligible?(unconfirmed)
    assert_instance_of FalseClass, RecordingStudioUser.access_eligible?(unconfirmed)
    assert_equal true, RecordingStudioUser.access_eligible?(identity)
    assert_equal true, RecordingStudioUser.access_eligible?(Object.new)
    assert_equal true, RecordingStudioUser.access_eligible?(nil)
    if defined?(RecordingStudioApi::ApiClient)
      assert_equal true, RecordingStudioUser.access_eligible?(RecordingStudioApi::ApiClient.allocate)
    end

    file, = RecordingStudioAccessible.configuration.access_actor_eligible.source_location
    assert_match(/recording_studio_user/, file.to_s)
  end

  test "a locked confirmed user stays eligible" do
    user = create_user("locked", confirm: true)
    RecordingStudioUser::SignInLock.create!(user: user, kind: "password", locked_at: Time.current)
    user.define_singleton_method(:access_locked?) { true }

    assert RecordingStudioUser::Services::AccountLockout.locked?(user, :password)
    assert_equal true, RecordingStudioUser.access_eligible?(user)
    assert_equal true, RecordingStudioAccessible.access_actor_eligible?(user)
  end

  test "an unconfirmed user gets no grant, request, or accept, and the invite is emailed" do
    owner = create_user("owner", confirm: true)
    recording = owned_workspace(owner)
    pending = create_user("pending", confirm: false)

    grant = RecordingStudioAccessible.grant_access(
      recording: recording, actor: pending, role: :view, manager_actor: owner
    )
    assert grant.failure?
    assert_match(/not eligible/i, grant.error.to_s)
    refute RecordingStudioAccessible.authorized?(actor: pending, recording: recording, role: :view)

    request = RecordingStudioAccessible.request_access(recording: recording, actor: pending, role: "view")
    assert request.failure?
    assert_match(/not eligible/i, request.error.to_s)

    invite = RecordingStudioAccessible.invite_access(
      recording: recording, email: pending.email, role: :view, manager_actor: owner
    )
    assert invite.success?, invite.error.to_s
    assert invite.value.invited?
    refute invite.value.granted?

    invitation = RecordingStudioAccessible::AccessInvitation.find_by!(
      email: pending.email,
      recording_id: recording.id
    )
    assert_nil invitation.accepted_at
    refute RecordingStudioAccessible.authorized?(actor: pending, recording: recording, role: :view)

    accepted = RecordingStudioAccessible.accept_access_invitation(invitation: invitation, actor: pending)
    assert accepted.failure?
    assert_match(/not eligible/i, accepted.error.to_s)
    assert_nil invitation.reload.accepted_at
  end

  test "a locked confirmed user can still be granted" do
    owner = create_user("grant-owner", confirm: true)
    member = create_user("grant-member", confirm: true)
    RecordingStudioUser::SignInLock.create!(user: member, kind: "otp", locked_at: Time.current)
    recording = owned_workspace(owner)

    grant = RecordingStudioAccessible.grant_access(
      recording: recording, actor: member, role: :view, manager_actor: owner
    )

    assert grant.success?, grant.error.to_s
    assert RecordingStudioAccessible.authorized?(actor: member, recording: recording, role: :view)
  end

  test "a host access_actor_eligible assignment is left in place" do
    user = create_user("host", confirm: true)
    configuration = RecordingStudioAccessible.configuration
    original = configuration.access_actor_eligible
    host = ->(_actor) { false }
    configuration.access_actor_eligible = host

    RecordingStudioUser::AccessEligibility.install!

    assert_same host, configuration.access_actor_eligible
    assert_equal false, RecordingStudioAccessible.access_actor_eligible?(user)
  ensure
    configuration.access_actor_eligible = original
  end

  test "password confirmation rolls back when the profile cannot be recorded" do
    user = create_user("rollback", confirm: false, first_name: "Roll", last_name: "Back")
    assert_nil RecordingStudioUser.profile_for(user)
    original = RecordingStudioUser::Directory.method(:record_profile!)

    error = assert_raises(StandardError) do
      RecordingStudioUser::Directory.define_singleton_method(:record_profile!) { |*| raise StandardError, "profile boom" }
      RecordingStudioUser::Services::ConfirmPasswordSignup.call(user: user, session: {})
    ensure
      RecordingStudioUser::Directory.define_singleton_method(:record_profile!, original)
    end

    assert_equal "profile boom", error.message
    user.reload
    refute user.confirmed?
    assert_nil RecordingStudioUser.profile_for(user)
    assert_equal "Roll", user.pending_profile_attributes["first_name"]
    assert user.valid_password?(PASSWORD)
  end

  test "otp registration stays without a profile and a confirmed create still records one" do
    otp = RecordingStudioUser.create_unconfirmed_user!(email: unique_email("otp"))

    refute otp.confirmed?
    assert_nil RecordingStudioUser.profile_for(otp)
    assert_nil otp.pending_profile_attributes

    oauth = create_user("oauth", confirm: true, first_name: "OAuth", last_name: "User")

    assert oauth.confirmed?
    assert_equal "OAuth", RecordingStudioUser.profile_for(oauth).first_name
    assert_nil oauth.pending_profile_attributes
    assert RecordingStudioAccessible.authorized?(
      actor: oauth,
      recording: RecordingStudioUser.profile_recording_for(oauth),
      role: :admin
    )
  end

  private

  def create_user(label, confirm:, first_name: "Ada", last_name: "Lovelace")
    RecordingStudioUser.create_user!(
      email: unique_email(label),
      password: PASSWORD,
      password_confirmation: PASSWORD,
      first_name: first_name,
      last_name: last_name,
      time_zone: "UTC",
      confirm: confirm
    )
  end

  def unique_email(label)
    "#{label}-#{SecureRandom.hex(4)}@example.com"
  end

  def owned_workspace(owner)
    workspace = Workspace.create!(name: "Eligibility #{SecureRandom.hex(4)}")
    recording = RecordingStudio.create_root_recording!(workspace, actor: owner)
    result = RecordingStudioAccessible.bootstrap_owner_access!(recording: recording, actor: owner)
    assert result.success?, result.error.to_s
    recording
  end
end
