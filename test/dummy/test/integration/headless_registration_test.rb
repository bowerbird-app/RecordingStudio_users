# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class HeadlessRegistrationTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  START_PATH = "/recording_studio_users/headless/registrations"
  VERIFY_PATH = "/recording_studio_users/headless/registrations/verify"
  JSON_HEADERS = { "CONTENT_TYPE" => "application/json", "ACCEPT" => "application/json" }.freeze

  setup do
    @config = RecordingStudioUser.config
    @originals = {
      headless_registration_enabled: @config.headless_registration_enabled,
      otp_enabled: @config.otp_enabled,
      otp_registration_enabled: @config.otp_registration_enabled,
      otp_login_enabled: @config.otp_login_enabled,
      primary_login_type: @config.primary_login_type,
      registration_authentication_methods: @config.registration_authentication_methods.dup,
      otp_max_attempts: @config.otp_max_attempts
    }
    @hooks = @config.after_registration_hooks.dup
    @config.after_registration_hooks.clear
    @hook_calls = []
    @config.after_registration ->(user:, method:) { @hook_calls << { user_id: user.id, method: method } }
    @events = []
    @subscriber = ActiveSupport::Notifications.subscribe(RecordingStudioUser::RegistrationCompleted::EVENT) do |*args|
      @events << args.last
    end
    enable_headless!
    ActionMailer::Base.deliveries.clear
    @previous_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
  end

  teardown do
    ActiveSupport::Notifications.unsubscribe(@subscriber)
    @config.after_registration_hooks.clear
    @hooks.each { |hook| @config.after_registration_hooks << hook }
    restore_config!
    Rails.cache = @previous_cache
    Rails.application.reload_routes!
  end

  test "two JSON requests register an OTP user without a session cookie" do
    email = unique_email("happy")

    start_body = start_registration!(email)
    assert_equal "verification_required", start_body.fetch("status")
    assert_match(/\A[0-9a-f-]{36}\z/i, start_body.fetch("challenge_id"))
    assert_equal @config.otp_expires_in.to_i, start_body.fetch("expires_in")
    refute_session_cookie!

    user = User.find_by!(email: email)
    refute user.confirmed?
    assert_equal 1, ActionMailer::Base.deliveries.size

    code = current_otp_code(user)
    post VERIFY_PATH, params: { challenge_id: start_body.fetch("challenge_id"), code: code }.to_json,
                      headers: JSON_HEADERS
    assert_response :success
    assert_equal({ "status" => "registered" }, response.parsed_body)
    refute_session_cookie!

    user.reload
    assert user.confirmed?
    assert RecordingStudioUser.profile_for(user)
    assert_equal [{ user_id: user.id, method: :otp }], @hook_calls
    assert_equal 1, @events.size
    assert_equal user.id, @events.first[:user_id]
    assert_equal :otp, @events.first[:method]

    get recording_studio_users.profile_path
    assert_response :redirect
  end

  test "calling start again reissues a challenge after the cooldown" do
    email = unique_email("reissue")
    first = start_registration!(email)
    user = User.find_by!(email: email)
    old_code = current_otp_code(user)

    post START_PATH, params: { email: email }.to_json, headers: JSON_HEADERS
    assert_response :too_many_requests

    travel @config.otp_resend_cooldown + 1.second
    second = start_registration!(email)
    refute_equal first.fetch("challenge_id"), second.fetch("challenge_id")
    assert RecordingStudioUser::OtpChallenge.find(first.fetch("challenge_id")).revoked?

    post VERIFY_PATH, params: { challenge_id: first.fetch("challenge_id"), code: old_code }.to_json,
                      headers: JSON_HEADERS
    assert_generic_verify_failure!

    new_code = current_otp_code(user)
    post VERIFY_PATH, params: { challenge_id: second.fetch("challenge_id"), code: new_code }.to_json,
                      headers: JSON_HEADERS
    assert_response :success
    assert user.reload.confirmed?
  end

  test "headless routes stay missing while the flag is off" do
    @config.headless_registration_enabled = false
    Rails.application.reload_routes!

    post START_PATH, params: { email: unique_email("off") }.to_json, headers: JSON_HEADERS
    assert_response :not_found
    post VERIFY_PATH, params: { challenge_id: SecureRandom.uuid, code: "123456" }.to_json, headers: JSON_HEADERS
    assert_response :not_found
  end

  test "otp flags off hide the headless endpoints" do
    @config.primary_login_type = :email
    @config.otp_enabled = false
    post START_PATH, params: { email: unique_email("otp-off") }.to_json, headers: JSON_HEADERS
    assert_response :not_found

    @config.otp_enabled = true
    @config.otp_registration_enabled = false
    post START_PATH, params: { email: unique_email("otp-reg-off") }.to_json, headers: JSON_HEADERS
    assert_response :not_found
  end

  test "non JSON content types are rejected" do
    post START_PATH, params: { email: unique_email("form") }
    assert_response :unsupported_media_type

    post VERIFY_PATH, params: { challenge_id: SecureRandom.uuid, code: "123456" }
    assert_response :unsupported_media_type
  end

  test "blank and invalid emails return 422" do
    post START_PATH, params: { email: "" }.to_json, headers: JSON_HEADERS
    assert_response :unprocessable_entity

    post START_PATH, params: { email: "not-an-email" }.to_json, headers: JSON_HEADERS
    assert_response :unprocessable_entity
    assert_nil User.find_by(email: "not-an-email")
  end

  test "a wrong code increments attempts and lockout uses the existing verifier" do
    email = unique_email("wrong")
    body = start_registration!(email)
    user = User.find_by!(email: email)
    challenge = RecordingStudioUser::OtpChallenge.find(body.fetch("challenge_id"))

    post VERIFY_PATH, params: { challenge_id: challenge.id, code: "000000" }.to_json, headers: JSON_HEADERS
    assert_generic_verify_failure!
    assert_equal 1, challenge.reload.attempts_count
    refute user.reload.confirmed?

    @config.otp_max_attempts.times do
      post VERIFY_PATH, params: { challenge_id: challenge.id, code: "000000" }.to_json, headers: JSON_HEADERS
      assert_generic_verify_failure!
    end
    assert challenge.reload.revoked?

    post VERIFY_PATH, params: { challenge_id: challenge.id, code: current_otp_code_or_blank(challenge) }.to_json,
                      headers: JSON_HEADERS
    assert_generic_verify_failure!
    refute user.reload.confirmed?
  end

  test "expired revoked consumed and replayed codes fail closed" do
    email = unique_email("stale")
    body = start_registration!(email)
    user = User.find_by!(email: email)
    code = current_otp_code(user)
    challenge = RecordingStudioUser::OtpChallenge.find(body.fetch("challenge_id"))

    travel @config.otp_expires_in + 1.second
    post VERIFY_PATH, params: { challenge_id: challenge.id, code: code }.to_json, headers: JSON_HEADERS
    assert_generic_verify_failure!
    refute user.reload.confirmed?

    travel_back
    challenge.update!(expires_at: @config.otp_expires_in.from_now, revoked_at: Time.current)
    post VERIFY_PATH, params: { challenge_id: challenge.id, code: code }.to_json, headers: JSON_HEADERS
    assert_generic_verify_failure!

    challenge.update!(revoked_at: nil)
    post VERIFY_PATH, params: { challenge_id: challenge.id, code: code }.to_json, headers: JSON_HEADERS
    assert_response :success

    post VERIFY_PATH, params: { challenge_id: challenge.id, code: code }.to_json, headers: JSON_HEADERS
    assert_generic_verify_failure!
    assert_equal 1, @events.size
  end

  test "start is rate limited per email" do
    email = unique_email("limit")
    start_registration!(email)

    post START_PATH, params: { email: email }.to_json, headers: JSON_HEADERS
    assert_response :too_many_requests
  end

  test "concurrent verify lets only one request finish registration" do
    email = unique_email("race")
    body = start_registration!(email)
    user = User.find_by!(email: email)
    code = current_otp_code(user)
    payload = { challenge_id: body.fetch("challenge_id"), code: code }.to_json

    statuses = []
    threads = Array.new(2) do
      Thread.new do
        session = open_session
        session.post VERIFY_PATH, params: payload, headers: JSON_HEADERS
        statuses << session.response.status
      end
    end
    threads.each(&:join)

    assert_equal 1, statuses.count(200)
    assert_equal 1, statuses.count(422)
    assert user.reload.confirmed?
    assert_equal 1, @events.size
    assert_equal 1, @hook_calls.size
  end

  test "login email change and password change challenge ids cannot register" do
    password_user = confirmed_password_user("purpose")
    login = RecordingStudioUser::OtpChallenge.issue_for!(user: password_user, purpose: "login", code: "123456")
    email_change = RecordingStudioUser::OtpChallenge.issue_for!(
      user: password_user, purpose: "email_change", target_email: unique_email("next"), code: "123456"
    )
    password_change = RecordingStudioUser::OtpChallenge.issue_for!(
      user: password_user, purpose: "password_change", code: "123456"
    )

    [login, email_change, password_change].each do |challenge|
      post VERIFY_PATH, params: { challenge_id: challenge.id, code: "123456" }.to_json, headers: JSON_HEADERS
      assert_generic_verify_failure!
      refute challenge.reload.consumed?
    end
  end

  test "confirmed invited password disabled and locked accounts stay suppressed" do
    confirmed = confirmed_password_user("confirmed")
    invited = invite_user!("invited")
    password_pending = unconfirmed_password_user("password")
    disabled = confirmed_password_user("disabled")
    locked = RecordingStudioUser.create_unconfirmed_user!(email: unique_email("locked"))

    assert_suppressed_start!(confirmed.email)
    assert confirmed.reload.confirmed?

    Rails.cache.clear
    invited_body = assert_suppressed_start!(invited.email)
    post VERIFY_PATH, params: { challenge_id: invited_body.fetch("challenge_id"), code: "123456" }.to_json,
                      headers: JSON_HEADERS
    assert_generic_verify_failure!
    refute invited.reload.confirmed?
    assert RecordingStudioUser::Invite.unconfirmed?(invited)

    Rails.cache.clear
    assert_suppressed_start!(password_pending.email)
    refute password_pending.reload.confirmed?

    with_disabled_email(disabled.email) do
      Rails.cache.clear
      assert_suppressed_start!(disabled.email)
    end

    with_locked_email(locked.email) do
      Rails.cache.clear
      body = assert_suppressed_start!(locked.email)
      assert_nil open_challenge(locked)
      post VERIFY_PATH, params: { challenge_id: body.fetch("challenge_id"), code: "123456" }.to_json,
                        headers: JSON_HEADERS
      assert_generic_verify_failure!
      refute locked.reload.confirmed?
    end
  end

  test "challenge_id is filtered from logged parameters" do
    filtered = ActiveSupport::ParameterFilter.new(Rails.application.config.filter_parameters)
    challenge_id = SecureRandom.uuid

    assert_equal "[FILTERED]", filtered.filter("challenge_id" => challenge_id)["challenge_id"]
  end

  test "browser OTP registration still signs the person in" do
    email = unique_email("browser")
    post "#{new_user_registration_path}/otp", params: { user: { email: email } }
    assert_redirected_to verify_user_registration_path

    user = User.find_by!(email: email)
    post verify_user_registration_path, params: { code: current_otp_code(user) }
    follow_redirect!
    assert user.reload.confirmed?
    get recording_studio_users.profile_path
    assert_response :success
  end

  private

  def enable_headless!
    @config.headless_registration_enabled = true
    Rails.application.reload_routes!
  end

  def restore_config!
    @originals.each do |setting, value|
      @config.public_send("#{setting}=", value)
    end
  end

  def start_registration!(email)
    post START_PATH, params: { email: email }.to_json, headers: JSON_HEADERS
    assert_response :success
    response.parsed_body
  end

  def assert_suppressed_start!(email)
    ActionMailer::Base.deliveries.clear
    body = start_registration!(email)
    assert_equal "verification_required", body.fetch("status")
    assert_match(/\A[0-9a-f-]{36}\z/i, body.fetch("challenge_id"))
    assert_nil RecordingStudioUser::OtpChallenge.find_by(id: body.fetch("challenge_id"))
    assert_empty ActionMailer::Base.deliveries
    body
  end

  def assert_generic_verify_failure!
    assert_response :unprocessable_entity
    assert_equal({ "error" => "verification_failed" }, response.parsed_body)
  end

  def refute_session_cookie!
    cookie = response.headers["Set-Cookie"].to_s
    refute_match(/session/i, cookie)
    refute_match(/remember/i, cookie)
  end

  def unique_email(label)
    "headless-#{label}-#{SecureRandom.hex(4)}@example.com"
  end

  def current_otp_code(user)
    open_challenge(user).decrypt_delivery_code!
  end

  def current_otp_code_or_blank(challenge)
    challenge.reload.decrypt_delivery_code! || "000000"
  end

  def open_challenge(user)
    RecordingStudioUser::OtpChallenge.where(user: user, purpose: "registration", consumed_at: nil, revoked_at: nil)
                                     .order(created_at: :desc)
                                     .first
  end

  def confirmed_password_user(label)
    RecordingStudioUser.create_user!(
      email: unique_email(label),
      password: "Password123!",
      first_name: "Case",
      last_name: "Study",
      time_zone: "UTC",
      confirm: true
    )
  end

  def unconfirmed_password_user(label)
    user = User.new(
      email: unique_email(label),
      password: "Password123!",
      password_confirmation: "Password123!",
      registered_with: "password"
    )
    user.save!
    user
  end

  def invite_user!(label)
    result = RecordingStudioUser.invite_user!(email: unique_email(label))
    raise result.error.to_s unless result.ok?

    result.user
  end

  def with_disabled_email(email)
    User.class_eval do
      alias_method :active_for_authentication_without_headless_disable, :active_for_authentication?
      define_method(:active_for_authentication?) do
        return false if self.email == email

        active_for_authentication_without_headless_disable
      end
    end
    yield
  ensure
    User.class_eval do
      alias_method :active_for_authentication?, :active_for_authentication_without_headless_disable
      remove_method :active_for_authentication_without_headless_disable
    end
  end

  def with_locked_email(email)
    User.class_eval do
      define_method(:access_locked?) { self.email == email }
    end
    yield
  ensure
    User.class_eval { remove_method :access_locked? if method_defined?(:access_locked?) }
  end
end
