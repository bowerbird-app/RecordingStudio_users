# frozen_string_literal: true

require "cgi"
require "test_helper"
require "devise/test/integration_helpers"

class PasswordChangeFlowTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers
  include ActiveSupport::Testing::TimeHelpers

  EVENT = RecordingStudioUser::PasswordChanged::EVENT
  NEW_PASSWORD = "NewPassword123!"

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
    @previous_password_change_enabled = RecordingStudioUser.config.password_change_enabled
    @previous_confirmation = RecordingStudioUser.config.require_password_confirmation
    RecordingStudioUser.config.password_change_enabled = true
    RecordingStudioUser.config.require_password_confirmation = false
  end

  teardown do
    ActiveSupport::Notifications.unsubscribe(@subscriber)
    Rails.cache = @previous_cache
    RecordingStudioUser.config.otp_enabled = @previous_otp_enabled
    RecordingStudioUser.config.password_change_enabled = @previous_password_change_enabled
    RecordingStudioUser.config.require_password_confirmation = @previous_confirmation
  end

  test "profile nav says change password when the account already has one" do
    sign_in @user

    get recording_studio_users.profile_path

    assert_response :success
    assert_select %(a[href="#{recording_studio_users.edit_password_profile_path}"]), text: "Change password"
    assert_select %(a[href="#{recording_studio_users.edit_email_profile_path}"]), text: "Change email"

    get recording_studio_users.edit_profile_path

    assert_response :success
    assert_select %(a[href="#{recording_studio_users.edit_password_profile_path}"]), text: "Change password"

    get recording_studio_users.edit_password_profile_path

    assert_response :success
    assert_includes page, "Change password"
    assert_includes page, "We'll email a code to this address."
    assert_select %(input[name="current_email"][disabled][value="#{@user.email}"])
    assert_select %(button), text: "Send code"
    assert_select %(a[href="#{recording_studio_users.edit_profile_path}"])
    refute_includes response.body, "&amp;#39;"
  end

  test "password change stays closed until the host turns it on" do
    refute_predicate RecordingStudioUser::Configuration.new, :password_change_enabled?
    RecordingStudioUser.config.password_change_enabled = false
    digest = @user.encrypted_password
    challenge = RecordingStudioUser::OtpChallenge.issue_for!(user: @user, purpose: "password_change", code: "123456")
    sign_in @user

    get recording_studio_users.profile_path

    assert_response :success
    assert_select %(a[href="#{recording_studio_users.edit_password_profile_path}"]), count: 0

    get recording_studio_users.edit_profile_path

    assert_response :success
    assert_select %(a[href="#{recording_studio_users.edit_password_profile_path}"]), count: 0

    each_password_action do |verb, path|
      public_send(verb, path, params: password_params)
      assert_response :not_found
    end

    sign_out @user
    each_password_action do |verb, path|
      public_send(verb, path, params: password_params)
      assert_response :not_found
    end

    assert_equal digest, @user.reload.encrypted_password
    refute challenge.reload.consumed?
    assert_equal 0, challenge.attempts_count
    assert_empty ActionMailer::Base.deliveries
    assert_empty @events
  end

  test "a profile the actor can only view hides the password link and refuses the routes" do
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
    digest = @user.encrypted_password
    sign_in @user

    get recording_studio_users.profile_path

    assert_response :success
    assert_select %(a[href="#{recording_studio_users.edit_password_profile_path}"]), count: 0

    each_password_action do |verb, path|
      public_send(verb, path, params: password_params)
      assert_response :forbidden
    end

    assert_equal digest, @user.reload.encrypted_password
    refute RecordingStudioUser::OtpChallenge.exists?(user: @user, purpose: "password_change")
    assert_empty ActionMailer::Base.deliveries
    assert_empty @events
  end

  test "guests are sent to sign in when password change is on" do
    each_password_action do |verb, path|
      public_send(verb, path, params: password_params)
      assert_redirected_to new_user_session_path
    end

    refute RecordingStudioUser::OtpChallenge.exists?(user: @user, purpose: "password_change")
  end

  test "a password account changes its password and stays signed in" do
    RecordingStudioUser.config.otp_enabled = false
    identity = @user.identities.create!(provider: "google_oauth2", uid: SecureRandom.hex(8), email: @user.email)
    digest = @user.encrypted_password
    RecordingStudioUser::PasswordFailure.create!(user: @user)
    RecordingStudioUser::SignInLock.create!(user: @user, kind: "password", locked_at: Time.current)
    assert RecordingStudioUser::Services::AccountLockout.locked?(@user, :password)
    sign_in @user

    post recording_studio_users.password_profile_path

    assert_redirected_to recording_studio_users.verify_password_profile_path
    challenge = open_challenge
    code = challenge.decrypt_delivery_code!
    assert_nil challenge.target_email
    assert_equal [@user.email], ActionMailer::Base.deliveries.last.to
    assert_includes ActionMailer::Base.deliveries.last.text_part.body.to_s,
                    RecordingStudioUser::OtpChallenge.display_code(code)

    follow_redirect!
    assert_response :success
    assert_includes page, "Check your email"
    assert_includes page, "Enter the code we sent to #{@user.email[0]}***@example.com"
    assert_select %(input[name="code"][id="password_change_code"])
    assert_select %(input[name="password"]), count: 0
    assert_select %(button), text: "Continue"
    assert_select %(form#resend-password-code-form[action="#{recording_studio_users.resend_password_profile_path}"])
    assert_select %(button[type="submit"][form="resend-password-code-form"]), text: "Resend code"
    refute_includes page, "Start over"
    code_at = response.body.index('id="password_change_code"')
    resend_at = response.body.index("Resend code")
    continue_at = response.body.index(">Continue<")
    assert code_at < resend_at
    assert resend_at < continue_at

    submit_code(code)

    assert_redirected_to recording_studio_users.new_password_profile_path
    assert challenge.reload.consumed?
    assert_nil challenge.verified_at
    follow_redirect!
    assert_response :success
    assert_includes page, "Choose a new password."
    assert_select %(input[name="code"]), count: 0
    assert_select %(input[name="password"][id="password"])
    assert_select %(input[name="password_confirmation"]), count: 0

    submit_new_password(NEW_PASSWORD)

    assert_redirected_to recording_studio_users.profile_path
    assert_equal "Password updated.", flash[:notice]
    follow_redirect!
    assert_response :success
    get recording_studio_users.profile_path
    assert_response :success
    @user.reload
    assert @user.valid_password?(NEW_PASSWORD)
    refute @user.valid_password?("Password123!")
    refute_equal digest, @user.encrypted_password
    assert challenge.reload.consumed?
    assert_equal [{ user_id: @user.id, action: :changed }], @events
    refute RecordingStudioUser::Services::AccountLockout.locked?(@user, :password)
    assert_equal 0, RecordingStudioUser::PasswordFailure.where(user_id: @user.id).count
    assert_equal identity.id, identity.reload.id
    notice = notice_mail("changed_heading")
    assert_equal [@user.email], notice.to
    assert_includes notice.text_part.body.to_s, "The password on your account was just changed."
    refute_includes notice.text_part.body.to_s, code

    sign_out @user
    # Host auth paths stay absolute. After an engine redirect, named helpers pick up the engine script name.
    post "/users/sign_in/password", params: { user: { email: @user.email, password: "Password123!" } }
    assert_response :unprocessable_entity
    post "/users/sign_in/password", params: { user: { email: @user.email, password: NEW_PASSWORD } }
    assert_response :redirect
  end

  test "an account with no password sets one and can sign in with it" do
    user = password_account("passwordless")
    user.update_columns(encrypted_password: "", registered_with: "otp")
    identity = user.identities.create!(provider: "google_oauth2", uid: SecureRandom.hex(8), email: user.email)
    sign_out user
    post "/users/sign_in/password", params: { user: { email: user.email, password: NEW_PASSWORD } }
    assert_response :unprocessable_entity
    ActionMailer::Base.deliveries.clear
    post "/users/password", params: { user: { email: user.email } }
    assert_redirected_to verify_user_session_path
    assert_equal I18n.t("recording_studio_user.auth.sign_in_with_sent_code"), flash[:notice]
    refute_empty ActionMailer::Base.deliveries

    Rails.cache.clear
    sign_in user
    get recording_studio_users.profile_path
    assert_select %(a[href="#{recording_studio_users.edit_password_profile_path}"]), text: "Set password"
    get recording_studio_users.edit_profile_path
    assert_select %(a[href="#{recording_studio_users.edit_password_profile_path}"]), text: "Set password"
    get recording_studio_users.edit_password_profile_path
    assert_includes page, "Set password"

    post recording_studio_users.password_profile_path
    challenge = RecordingStudioUser::OtpChallenge.find_by!(user: user, purpose: "password_change", consumed_at: nil)
    submit_code(challenge.decrypt_delivery_code!)
    assert_redirected_to recording_studio_users.new_password_profile_path
    submit_new_password(NEW_PASSWORD, verb: :patch)

    assert_redirected_to recording_studio_users.profile_path
    assert_equal "Password saved.", flash[:notice]
    follow_redirect!
    assert_response :success
    user.reload
    assert user.valid_password?(NEW_PASSWORD)
    assert_equal "otp", user.registered_with
    assert_equal identity.id, identity.reload.id
    assert_equal [{ user_id: user.id, action: :set }], @events
    assert_equal [user.email], notice_mail("set_heading").to

    sign_out user
    post "/users/sign_in/password", params: { user: { email: user.email, password: NEW_PASSWORD } }
    assert_response :redirect
    delete destroy_user_session_path
    ActionMailer::Base.deliveries.clear
    post "/users/password", params: { user: { email: user.email } }
    assert ActionMailer::Base.deliveries.any? { |mail| mail.to == [user.email] }
  end

  test "a bad password keeps the grant" do
    sign_in @user
    post recording_studio_users.password_profile_path
    challenge = open_challenge
    code = challenge.decrypt_delivery_code!
    digest = @user.encrypted_password
    submit_code(code)
    assert_redirected_to recording_studio_users.new_password_profile_path
    assert challenge.reload.consumed?
    assert_nil challenge.verified_at

    submit_new_password("")
    assert_response :unprocessable_entity
    assert_includes page, "Enter a password."
    assert_nil challenge.reload.verified_at

    submit_new_password("short")
    assert_response :unprocessable_entity
    assert_includes page, "Use at least 12 characters."
    assert_nil challenge.reload.verified_at
    assert_equal digest, @user.reload.encrypted_password
    assert_empty @events

    get recording_studio_users.new_password_profile_path
    assert_response :success
    submit_new_password(NEW_PASSWORD)
    assert_redirected_to recording_studio_users.profile_path
    assert @user.reload.valid_password?(NEW_PASSWORD)
    assert challenge.reload.verified_at.present?
  end

  test "a confirmation mismatch keeps the grant" do
    RecordingStudioUser.config.require_password_confirmation = true
    sign_in @user
    post recording_studio_users.password_profile_path
    challenge = open_challenge
    code = challenge.decrypt_delivery_code!
    digest = @user.encrypted_password
    submit_code(code)
    follow_redirect!
    assert_select %(input[name="password_confirmation"][id="password_confirmation"])

    submit_new_password(NEW_PASSWORD, confirmation: "OtherPassword123!")

    assert_response :unprocessable_entity
    assert_includes page, "Those passwords don't match."
    assert challenge.reload.consumed?
    assert_nil challenge.verified_at
    assert_equal digest, @user.reload.encrypted_password
    assert_empty @events

    submit_new_password(NEW_PASSWORD, confirmation: NEW_PASSWORD)
    assert_redirected_to recording_studio_users.profile_path
    assert @user.reload.valid_password?(NEW_PASSWORD)
    assert challenge.reload.verified_at.present?
  end

  test "wrong, expired, consumed, and wrong-purpose codes do not change the password" do
    sign_in @user
    post recording_studio_users.password_profile_path
    challenge = open_challenge
    code = challenge.decrypt_delivery_code!
    digest = @user.encrypted_password

    submit_code(code == "000000" ? "000001" : "000000")
    assert_response :unprocessable_entity
    assert_equal "That code did not work. Try again.", flash[:alert]
    assert_equal 1, challenge.reload.attempts_count
    refute challenge.consumed?

    challenge.update!(expires_at: 1.minute.ago)
    submit_code(code)
    assert_equal "That code expired. Request a new one.", flash[:alert]
    refute challenge.reload.consumed?

    challenge.update!(expires_at: 10.minutes.from_now, consumed_at: Time.current)
    submit_code(code)
    assert_equal "That code was already used.", flash[:alert]

    Rails.cache.clear
    post recording_studio_users.password_profile_path
    fresh = open_challenge
    fresh.update!(purpose: "login")
    submit_code(fresh.decrypt_delivery_code!)
    assert_equal "That code did not work.", flash[:alert]
    refute fresh.reload.consumed?
    assert_equal digest, @user.reload.encrypted_password
    assert_empty @events
    get recording_studio_users.new_password_profile_path
    assert_redirected_to recording_studio_users.edit_password_profile_path
  end

  test "another session and another user's code do not change this password" do
    sign_in @user
    post recording_studio_users.password_profile_path
    challenge = open_challenge
    code = challenge.decrypt_delivery_code!
    digest = @user.encrypted_password
    sign_in password_account("other-session")

    submit_code(code)

    assert_response :unprocessable_entity
    assert_equal "Start over with a new code.", flash[:alert]
    assert_equal 0, challenge.reload.attempts_count
    refute challenge.consumed?
    assert_equal digest, @user.reload.encrypted_password

    sign_in @user
    post recording_studio_users.password_profile_path
    foreign = open_challenge
    foreign_code = foreign.decrypt_delivery_code!
    other = password_account("other-code")
    foreign.update!(user: other)
    submit_code(foreign_code)

    assert_response :unprocessable_entity
    assert_equal "Start over with a new code.", flash[:alert]
    refute foreign.reload.consumed?
    assert_equal digest, @user.reload.encrypted_password
    refute other.reload.valid_password?(NEW_PASSWORD)
    assert_empty @events
  end

  test "resend waits, then replaces the open code" do
    sign_in @user
    post recording_studio_users.password_profile_path
    first = open_challenge

    post recording_studio_users.resend_password_profile_path

    assert_response :too_many_requests
    assert_equal "Give it a minute, then try again.", flash[:alert]
    refute first.reload.revoked?

    Rails.cache.clear
    post recording_studio_users.resend_password_profile_path

    assert_redirected_to recording_studio_users.verify_password_profile_path
    assert first.reload.revoked?
    second = open_challenge
    refute_equal first.id, second.id
    assert_equal [@user.email], ActionMailer::Base.deliveries.last.to
  end

  test "the account email and the request ip are rate limited" do
    sign_in @user
    digest = RecordingStudioUser::Services::OtpRateLimiter.email_key(@user.email)
    RecordingStudioUser::Services::OtpRateLimiter.allow_request!(scope: :issue, key: digest, type: :email)

    post recording_studio_users.password_profile_path

    assert_response :too_many_requests
    assert_nil open_challenge

    Rails.cache.clear
    RecordingStudioUser::Services::OtpRateLimiter.allow_request!(scope: :issue, key: "127.0.0.1", type: :ip)
    post recording_studio_users.password_profile_path

    assert_response :too_many_requests
    assert_nil open_challenge
    assert_empty @events
  end

  test "an otp lock refuses the code and does not change the password" do
    sign_in @user
    RecordingStudioUser::SignInLock.create!(user: @user, kind: "otp", locked_at: Time.current)
    digest = @user.encrypted_password

    post recording_studio_users.password_profile_path

    assert_response :unprocessable_entity
    assert_includes page, "We couldn't send that code."
    refute RecordingStudioUser::OtpChallenge.exists?(user: @user, purpose: "password_change")

    RecordingStudioUser::SignInLock.where(user: @user, kind: "otp").delete_all
    Rails.cache.clear
    post recording_studio_users.password_profile_path
    challenge = open_challenge
    code = challenge.decrypt_delivery_code!
    RecordingStudioUser::SignInLock.create!(user: @user, kind: "otp", locked_at: Time.current)
    submit_code(code)

    assert_response :unprocessable_entity
    refute challenge.reload.consumed?
    assert_equal digest, @user.reload.encrypted_password
    assert_empty @events
    get recording_studio_users.new_password_profile_path
    assert_redirected_to recording_studio_users.edit_password_profile_path
  end

  test "verify without an open code starts over" do
    sign_in @user

    get recording_studio_users.verify_password_profile_path

    assert_redirected_to recording_studio_users.edit_password_profile_path
    assert_equal "Start again to get a new code.", flash[:alert]
  end

  test "the new password screen stays closed without a grant" do
    sign_in @user
    digest = @user.encrypted_password

    get recording_studio_users.new_password_profile_path
    assert_redirected_to recording_studio_users.edit_password_profile_path
    assert_equal "Start again to get a new code.", flash[:alert]

    post recording_studio_users.new_password_profile_path, params: { password: NEW_PASSWORD }
    assert_redirected_to recording_studio_users.edit_password_profile_path
    patch recording_studio_users.new_password_profile_path, params: { password: NEW_PASSWORD }
    assert_redirected_to recording_studio_users.edit_password_profile_path
    refute @user.reload.valid_password?(NEW_PASSWORD)
    assert_equal digest, @user.encrypted_password
    assert_empty @events
  end

  test "an expired grant and a stale code cannot set a password" do
    sign_in @user
    post recording_studio_users.password_profile_path
    challenge = open_challenge
    submit_code(challenge.decrypt_delivery_code!)
    assert_redirected_to recording_studio_users.new_password_profile_path
    digest = @user.encrypted_password

    travel 11.minutes do
      get recording_studio_users.new_password_profile_path
      assert_redirected_to recording_studio_users.edit_password_profile_path
      post recording_studio_users.new_password_profile_path, params: { password: NEW_PASSWORD }
      assert_redirected_to recording_studio_users.edit_password_profile_path
    end

    Rails.cache.clear
    post recording_studio_users.password_profile_path
    challenge = open_challenge
    submit_code(challenge.decrypt_delivery_code!)
    challenge.update!(consumed_at: 11.minutes.ago)
    post recording_studio_users.new_password_profile_path, params: { password: NEW_PASSWORD }
    assert_redirected_to recording_studio_users.edit_password_profile_path
    assert_equal digest, @user.reload.encrypted_password
    assert_nil challenge.reload.verified_at
    assert_empty @events
  end

  test "another user's grant cannot set this password" do
    sign_in @user
    post recording_studio_users.password_profile_path
    challenge = open_challenge
    submit_code(challenge.decrypt_delivery_code!)
    grant = session[:password_change_grant]
    other = password_account("grant-holder")
    sign_in other
    session[:password_change_grant] = grant

    get recording_studio_users.new_password_profile_path
    assert_redirected_to recording_studio_users.edit_password_profile_path
    post recording_studio_users.new_password_profile_path, params: { password: NEW_PASSWORD }
    assert_redirected_to recording_studio_users.edit_password_profile_path
    refute other.reload.valid_password?(NEW_PASSWORD)
    refute @user.reload.valid_password?(NEW_PASSWORD)
    assert_nil challenge.reload.verified_at
    assert_empty @events
  end

  test "a replayed session cookie cannot set the password again" do
    sign_in @user
    post recording_studio_users.password_profile_path
    challenge = open_challenge
    submit_code(challenge.decrypt_delivery_code!)
    follow_redirect!
    assert_response :success
    saved = cookies.to_hash

    submit_new_password(NEW_PASSWORD)
    assert_redirected_to recording_studio_users.profile_path
    assert @user.reload.valid_password?(NEW_PASSWORD)
    assert challenge.reload.verified_at.present?

    submit_new_password("ReplayPassword123!")
    assert_redirected_to recording_studio_users.edit_password_profile_path
    assert @user.reload.valid_password?(NEW_PASSWORD)
    refute @user.valid_password?("ReplayPassword123!")

    restore_cookies(saved)
    submit_new_password("CookieReplay123!")
    assert_redirected_to new_user_session_path
    assert @user.reload.valid_password?(NEW_PASSWORD)
    refute @user.valid_password?("CookieReplay123!")
  end

  test "a grant already marked used cannot set a password" do
    sign_in @user
    post recording_studio_users.password_profile_path
    challenge = open_challenge
    digest = @user.encrypted_password
    submit_code(challenge.decrypt_delivery_code!)
    follow_redirect!
    assert_response :success
    challenge.update!(verified_at: Time.current)

    submit_new_password(NEW_PASSWORD)

    assert_redirected_to recording_studio_users.edit_password_profile_path
    assert_equal digest, @user.reload.encrypted_password
    refute @user.valid_password?(NEW_PASSWORD)
    assert_empty @events
  end

  private

  def password_account(label, email: nil)
    user = RecordingStudioUser.create_user!(
      email: email || unique_email(label),
      password: "Password123!",
      first_name: "Password",
      last_name: "Change",
      time_zone: "UTC",
      confirm: true
    )
    accept_pending_live_terms!(user)
    user
  end

  def each_password_action
    yield :get, recording_studio_users.edit_password_profile_path
    yield :post, recording_studio_users.password_profile_path
    yield :get, recording_studio_users.verify_password_profile_path
    yield :post, recording_studio_users.verify_password_profile_path
    yield :post, recording_studio_users.resend_password_profile_path
    yield :get, recording_studio_users.new_password_profile_path
    yield :post, recording_studio_users.new_password_profile_path
    yield :patch, recording_studio_users.new_password_profile_path
  end

  def password_params
    { password: NEW_PASSWORD, password_confirmation: NEW_PASSWORD, code: "000000" }
  end

  def submit_code(code)
    post recording_studio_users.verify_password_profile_path, params: { code: code }
  end

  def submit_new_password(password, confirmation: nil, verb: :post)
    params = { password: password }
    params[:password_confirmation] = confirmation unless confirmation.nil?
    public_send(verb, recording_studio_users.new_password_profile_path, params: params)
  end

  def restore_cookies(snapshot)
    cookies.to_hash.each_key { |name| cookies.delete(name) }
    snapshot.each { |name, value| cookies[name] = value }
  end

  def open_challenge
    RecordingStudioUser::OtpChallenge.where(user: @user, purpose: "password_change", consumed_at: nil, revoked_at: nil)
                                     .order(created_at: :desc)
                                     .first
  end

  def page
    CGI.unescapeHTML(response.body)
  end

  def unique_email(label)
    "#{label}-#{SecureRandom.hex(4)}@example.com"
  end

  def notice_mail(heading_key)
    subject = I18n.t("recording_studio_user.profile.password_changed.#{heading_key}")
    ActionMailer::Base.deliveries.reverse.find { |mail| mail.subject == subject }
  end
end
