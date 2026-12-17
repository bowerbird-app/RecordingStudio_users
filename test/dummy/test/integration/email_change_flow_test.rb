# frozen_string_literal: true

require "cgi"
require "test_helper"
require "devise/test/integration_helpers"

class EmailChangeFlowTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  EVENT = RecordingStudioUser::EmailChanged::EVENT

  setup do
    @previous_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    ActionMailer::Base.deliveries.clear
    @events = []
    @subscriber = ActiveSupport::Notifications.subscribe(EVENT) do |_name, _start, _finish, _id, payload|
      @events << payload
    end
    @user = password_account("owner")
    @previous_otp_enabled = RecordingStudioUser.config.otp_enabled
    @previous_email_change_enabled = RecordingStudioUser.config.email_change_enabled
    @previous_password_lock_max = RecordingStudioUser.config.password_lockout_max_failures
    RecordingStudioUser.config.email_change_enabled = true
  end

  teardown do
    ActiveSupport::Notifications.unsubscribe(@subscriber)
    Rails.cache = @previous_cache
    RecordingStudioUser.config.otp_enabled = @previous_otp_enabled
    RecordingStudioUser.config.email_change_enabled = @previous_email_change_enabled
    RecordingStudioUser.config.password_lockout_max_failures = @previous_password_lock_max
    clear_race_callback
  end

  test "edit profile links to change email and a password account must confirm it" do
    assert_predicate RecordingStudioUser.config, :email_change_enabled?
    sign_in @user

    get recording_studio_users.profile_path

    assert_response :success
    assert_select %(a[href="#{recording_studio_users.edit_email_profile_path}"]), text: "Change email"

    get recording_studio_users.edit_profile_path

    assert_response :success
    assert_select %(input[name="current_email"][disabled][value="#{@user.email}"])
    assert_select %(a[href="#{recording_studio_users.edit_email_profile_path}"]), text: "Change email"
    refute_select %(a), text: "Change"
    last_name_at = response.body.index('name="user[last_name]"')
    email_at = response.body.index('name="current_email"')
    time_zone_at = response.body.index('name="user[time_zone]"')
    assert last_name_at
    assert email_at
    assert time_zone_at
    assert_operator last_name_at, :<, email_at
    assert_operator email_at, :<, time_zone_at
    refute_includes response.body, "flat-pack-divider"
    assert_equal 1, response.body.scan("md:grid-cols-2").size

    original_email = @user.email
    patch recording_studio_users.profile_path, params: {
      user: {
        first_name: "Profile",
        last_name: "User",
        time_zone: "UTC",
        email: "hijack-#{SecureRandom.hex(4)}@example.com"
      },
      current_email: "also-hijack@example.com"
    }

    assert_redirected_to recording_studio_users.profile_path
    assert_equal original_email, @user.reload.email

    get recording_studio_users.edit_email_profile_path

    assert_response :success
    assert_includes page, "Change email"
    assert_includes page, "We'll send a code to the new address."
    refute_includes response.body, "&amp;#39;"
    assert_select %(input[name="current_email"][disabled][value="#{@user.email}"])
    assert_select %(input[name="current_password"])
    assert_select %(a[href="#{recording_studio_users.edit_profile_path}"])
    assert_equal 1, response.body.scan("md:grid-cols-2").size
  end

  test "email change stays closed until the host turns it on" do
    RecordingStudioUser.config.email_change_enabled = false
    original_email = @user.email
    sign_in @user

    get recording_studio_users.profile_path

    assert_response :success
    assert_select %(a[href="#{recording_studio_users.edit_email_profile_path}"]), count: 0

    get recording_studio_users.edit_profile_path

    assert_response :success
    assert_select %(input[name="current_email"][disabled][value="#{original_email}"])
    assert_select %(a[href="#{recording_studio_users.edit_email_profile_path}"]), count: 0

    each_email_action do |verb, path|
      public_send(verb, path, params: email_params(unique_email("closed")))
      assert_response :not_found
    end

    sign_out @user
    each_email_action do |verb, path|
      public_send(verb, path, params: email_params(unique_email("closed-guest")))
      assert_response :not_found
    end

    assert_equal original_email, @user.reload.email
    refute RecordingStudioUser::OtpChallenge.exists?(purpose: "email_change")
    assert_empty ActionMailer::Base.deliveries
    assert_empty @events
  end

  test "a profile the actor can only view hides change email" do
    recording = RecordingStudioUser.profile_recording_for(@user)
    admin_access = RecordingStudio::Recording.find_by!(
      parent_recording_id: recording.id,
      recordable_type: "RecordingStudio::Access",
      trashed_at: nil
    )
    RecordingStudioAccessible.grant_access(recording: recording, actor: @user, role: :view, manager_actor: @user)
    RecordingStudioAccessible.revoke_access(
      recording: recording,
      access_recording: admin_access,
      manager_actor: @user,
      allow_last_admin_removal: true
    )
    refute RecordingStudioUser::ProfileAccess.authorized?(@user, recording, role: :edit)
    assert RecordingStudioUser::ProfileAccess.authorized?(@user, recording, role: :view)

    sign_in @user
    get recording_studio_users.profile_path

    assert_response :success
    assert_select %(a[href="#{recording_studio_users.edit_email_profile_path}"]), count: 0

    get recording_studio_users.edit_profile_path

    assert_response :forbidden
  end

  test "guests and accounts without edit access are refused on every action" do
    each_email_action do |verb, path|
      public_send(verb, path, params: email_params("next@example.com"))
      assert_redirected_to new_user_session_path
    end

    sign_in ungranted_account
    each_email_action do |verb, path|
      public_send(verb, path, params: email_params("next@example.com"))
      assert_response :forbidden
    end

    assert_equal @user.email, @user.reload.email
    refute RecordingStudioUser::OtpChallenge.exists?(purpose: "email_change")
    assert_empty ActionMailer::Base.deliveries
    assert_empty @events
  end

  test "a missing, wrong, or locked password fails closed before the address is checked" do
    taken = password_account("taken")
    sign_in @user

    submit_email("   ", password: "")
    assert_response :unprocessable_entity
    assert_includes page, "That password did not match."
    refute_includes page, "Enter an email address."

    submit_email(taken.email, password: "WrongPass1!")
    assert_response :unprocessable_entity
    assert_includes page, "That password did not match."
    refute_includes page, "That email is already in use."

    RecordingStudioUser.config.password_lockout_max_failures = 1
    locked_address = unique_email("locked")
    submit_email(locked_address, password: "WrongPass1!")
    submit_email(locked_address)

    assert_response :unprocessable_entity
    assert_includes page, "That password did not match."
    assert_equal @user.email, @user.reload.email
    refute RecordingStudioUser::OtpChallenge.exists?(user: @user, purpose: "email_change")
    refute_mailed_to(locked_address)
    assert_empty @events
  end

  test "blank, invalid, unchanged, and taken addresses are validation errors" do
    taken = password_account("taken-address")
    sign_in @user

    {
      "" => "Enter an email address.",
      "   " => "Enter an email address.",
      "not-an-email" => "That email doesn't look right.",
      "  #{@user.email.upcase} " => "That's already your email.",
      "  #{taken.email.upcase} " => "That email is already in use."
    }.each do |email, message|
      submit_email(email)
      assert_response :unprocessable_entity
      assert_includes page, message
    end

    assert_equal @user.email, @user.reload.email
    refute RecordingStudioUser::OtpChallenge.exists?(user: @user, purpose: "email_change")
    assert_empty ActionMailer::Base.deliveries
    assert_empty @events
  end

  test "a password account verifies the new address and the old address is told" do
    RecordingStudioUser.config.otp_enabled = false
    identity = @user.identities.create!(
      provider: "google_oauth2",
      uid: SecureRandom.hex(8),
      email: "kept-login@example.com"
    )
    previous = @user.email
    password_digest = @user.encrypted_password
    registered_with = @user.registered_with
    confirmed_at = @user.confirmed_at
    target = "  New.User@Example.com "
    sign_in @user

    submit_email(target)

    assert_redirected_to recording_studio_users.verify_email_profile_path
    challenge = open_challenge
    code = challenge.decrypt_delivery_code!
    assert_equal "new.user@example.com", challenge.target_email
    assert_code_secret(challenge, code)
    assert_equal ["new.user@example.com"], ActionMailer::Base.deliveries.last.to
    assert_includes ActionMailer::Base.deliveries.last.text_part.body.to_s, RecordingStudioUser::OtpChallenge.display_code(code)

    follow_redirect!
    assert_response :success
    assert_includes page, "Check your email"
    assert_includes page, "Enter the code we sent to n***@example.com"
    assert_select %(a[href="#{recording_studio_users.edit_email_profile_path}"])
    assert_select %(input[name="code"][id="email_change_code"])

    submit_code("#{code[0, 3]}-#{code[3, 3]}")

    assert_redirected_to recording_studio_users.profile_path
    assert_equal "Email updated.", flash[:notice]
    @user.reload
    assert_equal "new.user@example.com", @user.email
    assert_nil @user.unconfirmed_email
    assert_equal confirmed_at, @user.confirmed_at
    assert_equal password_digest, @user.encrypted_password
    assert_equal registered_with, @user.registered_with
    assert challenge.reload.consumed?
    assert_equal [{ user_id: @user.id, previous_email: previous, email: "new.user@example.com" }], @events
    kept = identity.reload
    assert_equal identity.id, kept.id
    assert_equal @user.id, kept.user_id
    assert_equal "kept-login@example.com", kept.email
    notice = mail_to(previous)
    assert_equal I18n.t("recording_studio_user.profile.email_changed.heading"), notice.subject
    assert_includes notice.text_part.body.to_s, "new.user@example.com"
    assert_includes notice.text_part.body.to_s, "If you didn't do this, reset your password."
    refute_includes notice.text_part.body.to_s, code
    refute_includes notice.text_part.body.to_s, "This code expires"
  end

  test "an account with no password changes email from the signed-in session" do
    user = password_account("passwordless")
    user.update_columns(encrypted_password: "", registered_with: "otp")
    identity = user.identities.create!(provider: "google_oauth2", uid: SecureRandom.hex(8), email: user.email)
    previous = user.email
    target = unique_email("next")
    sign_in user

    get recording_studio_users.edit_email_profile_path

    assert_response :success
    assert_select %(input[name="current_password"]), count: 0

    post recording_studio_users.email_profile_path, params: { email: target, current_password: "WrongPass1!" }

    assert_redirected_to recording_studio_users.verify_email_profile_path
    challenge = RecordingStudioUser::OtpChallenge.find_by!(user: user, purpose: "email_change", consumed_at: nil)
    submit_code(challenge.decrypt_delivery_code!)

    assert_redirected_to recording_studio_users.profile_path
    assert_equal target, user.reload.email
    assert_nil user.unconfirmed_email
    assert_equal "", user.encrypted_password
    assert_equal "otp", user.registered_with
    assert_equal identity.id, identity.reload.id
    assert_equal user.id, identity.user_id
    assert_equal previous, identity.email
    assert_equal [{ user_id: user.id, previous_email: previous, email: target }], @events
    assert_equal [previous], mail_to(previous).to
  end

  test "wrong, expired, revoked, and over-attempted codes do not change the email" do
    sign_in @user
    target = unique_email("otp")
    submit_email(target)
    challenge = open_challenge
    code = challenge.decrypt_delivery_code!

    submit_code(code == "000000" ? "000001" : "000000")
    assert_response :unprocessable_entity
    assert_equal "That code did not work. Try again.", flash[:alert]
    assert_equal 1, challenge.reload.attempts_count
    refute challenge.consumed?

    challenge.update!(expires_at: 1.minute.ago)
    submit_code(code)
    assert_equal "That code expired. Request a new one.", flash[:alert]
    refute challenge.reload.consumed?

    challenge.update!(expires_at: 10.minutes.from_now, revoked_at: Time.current)
    submit_code(code)
    assert_equal "That code is no longer valid.", flash[:alert]

    Rails.cache.clear
    submit_email(target)
    fresh = open_challenge
    wrong = fresh.decrypt_delivery_code! == "111111" ? "222222" : "111111"
    RecordingStudioUser.config.otp_max_attempts.times { submit_code(wrong) }
    assert_equal "That code did not work. Try again.", flash[:alert]
    assert fresh.reload.revoked?
    submit_code(wrong)
    assert_equal "That code is no longer valid.", flash[:alert]
    assert_equal @user.email, @user.reload.email
    assert_empty @events
  end

  test "a mismatched session does not burn the code" do
    sign_in @user
    submit_email(unique_email("session"))
    challenge = open_challenge
    code = challenge.decrypt_delivery_code!
    sign_in password_account("other-session")

    submit_code(code)

    assert_response :unprocessable_entity
    assert_equal "Start over with a new code.", flash[:alert]
    assert_equal 0, challenge.reload.attempts_count
    refute challenge.consumed?
    assert_equal @user.email, @user.reload.email
    assert_empty @events
  end

  test "a code for someone else does not change this account" do
    other = password_account("other-code")
    sign_in @user
    submit_email(unique_email("foreign"))
    challenge = open_challenge
    code = challenge.decrypt_delivery_code!
    challenge.update!(user: other)

    submit_code(code)

    assert_response :unprocessable_entity
    assert_equal "Start over with a new code.", flash[:alert]
    refute challenge.reload.consumed?
    assert_equal other.id, challenge.user_id
    assert_equal @user.email, @user.reload.email
    assert_equal other.email, other.reload.email
    assert_empty @events
  end

  test "resend waits, then replaces the open code" do
    sign_in @user
    target = unique_email("resend")
    submit_email(target)
    first = open_challenge

    post recording_studio_users.resend_email_profile_path

    assert_response :too_many_requests
    assert_equal "Give it a minute, then try again.", flash[:alert]
    refute first.reload.revoked?

    Rails.cache.clear
    post recording_studio_users.resend_email_profile_path

    assert_redirected_to recording_studio_users.verify_email_profile_path
    assert first.reload.revoked?
    second = open_challenge
    assert_equal target, second.target_email
    refute_equal first.id, second.id
    assert_equal [target], ActionMailer::Base.deliveries.last.to
  end

  test "a new address and the request ip are rate limited" do
    sign_in @user
    target = unique_email("limited")
    digest = RecordingStudioUser::Services::OtpRateLimiter.email_key(target)
    RecordingStudioUser::Services::OtpRateLimiter.allow_request!(scope: :issue, key: digest, type: :email)

    submit_email(target)

    assert_response :too_many_requests
    assert_equal "Give it a minute, then try again.", flash[:alert]
    assert_nil open_challenge

    Rails.cache.clear
    RecordingStudioUser::Services::OtpRateLimiter.allow_request!(scope: :issue, key: "127.0.0.1", type: :ip)
    submit_email(unique_email("other-limit"))

    assert_response :too_many_requests
    assert_nil open_challenge
    assert_empty @events
  end

  test "an address taken before verify rolls the code back" do
    sign_in @user
    target = unique_email("sniped")
    previous = @user.email
    submit_email(target)
    challenge = open_challenge
    password_account("sniper", email: target)

    submit_code(challenge.decrypt_delivery_code!)

    assert_redirected_to recording_studio_users.edit_email_profile_path
    assert_equal "That email is already in use.", flash[:alert]
    refute challenge.reload.consumed?
    assert_equal previous, @user.reload.email
    assert_empty @events
  end

  test "a unique index race at verify is a validation error and does not consume the code" do
    sign_in @user
    target = unique_email("race")
    previous = @user.email
    submit_email(target)
    challenge = open_challenge

    with_email_race(target) { submit_code(challenge.decrypt_delivery_code!) }

    assert_redirected_to recording_studio_users.edit_email_profile_path
    assert_equal "That email is already in use.", flash[:alert]
    refute challenge.reload.consumed?
    assert_equal previous, @user.reload.email
    assert_nil User.find_by(email: target)
    assert_empty @events
  end

  test "an otp lock tells the person the code could not be sent" do
    sign_in @user
    RecordingStudioUser::SignInLock.create!(user: @user, kind: "otp", locked_at: Time.current)

    submit_email(unique_email("otp-locked"))

    assert_response :unprocessable_entity
    assert_includes page, "We couldn't send that code."
    refute RecordingStudioUser::OtpChallenge.exists?(user: @user, purpose: "email_change")
    assert_equal @user.email, @user.reload.email
    assert_empty @events
  end

  test "verify without an open code starts over" do
    sign_in @user

    get recording_studio_users.verify_email_profile_path

    assert_redirected_to recording_studio_users.edit_email_profile_path
    assert_equal "Start again with the new address.", flash[:alert]
  end

  private

  def password_account(label, email: nil)
    user = RecordingStudioUser.create_user!(
      email: email || unique_email(label),
      password: "Password123!",
      first_name: "Email",
      last_name: "Change",
      time_zone: "UTC",
      confirm: true
    )
    accept_pending_live_terms!(user)
    user
  end

  def ungranted_account
    user = User.new(
      email: unique_email("ungranted"),
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    user.skip_confirmation!
    user.save!
    RecordingStudioUser.people_root.record(RecordingStudioUser::Profile) do |profile|
      profile.user_id = user.id
      profile.first_name = "No"
      profile.last_name = "Grant"
      profile.time_zone = "UTC"
    end
    user
  end

  def each_email_action
    yield :get, recording_studio_users.edit_email_profile_path
    yield :post, recording_studio_users.email_profile_path
    yield :get, recording_studio_users.verify_email_profile_path
    yield :post, recording_studio_users.verify_email_profile_path
    yield :post, recording_studio_users.resend_email_profile_path
  end

  def email_params(email)
    { email: email, current_password: "Password123!", code: "000000" }
  end

  def submit_email(email, password: "Password123!")
    post recording_studio_users.email_profile_path, params: { email: email, current_password: password }
  end

  def submit_code(code)
    post recording_studio_users.verify_email_profile_path, params: { code: code }
  end

  def open_challenge
    RecordingStudioUser::OtpChallenge.where(user: @user, purpose: "email_change", consumed_at: nil, revoked_at: nil)
                                     .order(created_at: :desc)
                                     .first
  end

  def page
    CGI.unescapeHTML(response.body)
  end

  def unique_email(label)
    "#{label}-#{SecureRandom.hex(4)}@example.com"
  end

  def mail_to(address)
    ActionMailer::Base.deliveries.reverse.find { |mail| mail.to == [address] }
  end

  def refute_mailed_to(address)
    refute ActionMailer::Base.deliveries.any? { |mail| mail.to == [address] }
  end

  def assert_code_secret(challenge, code)
    visible = challenge.attributes.except("delivery_code_ciphertext")
    refute_includes visible.to_json, code
    refute_equal code, challenge.code_digest
    refute_equal code, challenge.delivery_code_ciphertext
  end

  def with_email_race(email)
    User.define_method(:plant_taken_email_for_change) do
      return unless email_changed? && self.email == email

      now = Time.current
      self.class.insert_all!([{
        email: email,
        encrypted_password: "",
        registered_with: "password",
        created_at: now,
        updated_at: now
      }])
    end
    User.before_save :plant_taken_email_for_change
    yield
  ensure
    clear_race_callback
  end

  def clear_race_callback
    return unless User.method_defined?(:plant_taken_email_for_change)

    User.skip_callback(:save, :before, :plant_taken_email_for_change)
    User.undef_method(:plant_taken_email_for_change)
  end
end
