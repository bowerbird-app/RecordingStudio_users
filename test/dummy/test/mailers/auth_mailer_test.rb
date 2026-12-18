# frozen_string_literal: true

require "test_helper"

class AuthMailerTest < ActiveSupport::TestCase
  setup do
    @previous_cache = Rails.cache
    Rails.cache = ActiveSupport::Cache::MemoryStore.new
    ActionMailer::Base.deliveries.clear
    @previous_mail_from = RecordingStudioUser.config.mail_from
  end

  teardown do
    Rails.cache = @previous_cache
    RecordingStudioUser.config.mail_from = @previous_mail_from
  end

  test "registration email sends the code to the unconfirmed address" do
    user = unconfirmed_user("registration")
    result = issue(user, :registration)
    code = result.challenge.decrypt_delivery_code!
    mail = ActionMailer::Base.deliveries.last

    assert_equal [user.email], mail.to
    assert_equal ["from@example.com"], mail.from
    assert_equal I18n.t("recording_studio_user.otp.confirm_heading", app_name: app_name), mail.subject
    assert_code_mail(mail, code, "recording_studio_user.otp.registration_intro")
    assert_code_stays_out_of_storage(code)
    message = RecordingStudioUser.otp_message(result.challenge.id)
    assert_equal mail.subject, message.fetch(:title)
    assert_includes message.fetch(:body), RecordingStudioUser::OtpChallenge.display_code(code)
    assert_nil message.fetch(:url)
  end

  test "confirmation uses the registration email" do
    user = password_user("confirm", confirm: false)
    result = issue(user, :confirmation)
    code = result.challenge.decrypt_delivery_code!
    mail = ActionMailer::Base.deliveries.last

    assert result.issued?
    assert_equal [user.email], mail.to
    assert_equal I18n.t("recording_studio_user.otp.confirm_heading", app_name: app_name), mail.subject
    assert_code_mail(mail, code, "recording_studio_user.otp.registration_intro")
    assert_code_stays_out_of_storage(code)
  end

  test "login email sends the code and the public message keeps the code page path" do
    user = password_user("login")
    result = issue(user, :login)
    code = result.challenge.decrypt_delivery_code!
    mail = ActionMailer::Base.deliveries.last

    assert_equal [user.email], mail.to
    assert_equal I18n.t("recording_studio_user.otp.sign_in_heading", app_name: app_name), mail.subject
    assert_code_mail(mail, code, "recording_studio_user.otp.login_intro")
    assert_code_stays_out_of_storage(code)
    message = RecordingStudioUser.otp_message(result.challenge.id)
    assert_equal "#{RecordingStudioUser.config.mount_path}/otp_codes/#{result.challenge.id}", message.fetch(:url)
    assert_includes message.fetch(:body), RecordingStudioUser::OtpChallenge.display_code(code)
  end

  test "a French profile locale changes the subject and an unknown locale stays on the default" do
    french = password_user("french")
    set_locale(french, "fr")
    issue(french, :login)
    assert_equal I18n.t("recording_studio_user.otp.sign_in_heading", app_name: app_name, locale: :fr), ActionMailer::Base.deliveries.last.subject

    ActionMailer::Base.deliveries.clear
    unknown = password_user("unknown-locale")
    set_locale(unknown, "ja")
    issue(unknown, :login)
    assert_equal I18n.t("recording_studio_user.otp.sign_in_heading", app_name: app_name), ActionMailer::Base.deliveries.last.subject
  end

  test "mail_from replaces the host mailer default" do
    RecordingStudioUser.config.mail_from = "codes@example.com"
    user = password_user("from")
    issue(user, :login)

    assert_equal ["codes@example.com"], ActionMailer::Base.deliveries.last.from
  end

  test "from uses a host mailer proc, then ActionMailer::Base when that class is absent" do
    mailer = ApplicationMailer
    previous = mailer.default[:from]
    mailer.default from: -> { "proc@example.com" }
    issue(password_user("proc-from"), :login)
    assert_equal ["proc@example.com"], ActionMailer::Base.deliveries.last.from
    mailer.default from: previous

    ActionMailer::Base.deliveries.clear
    Object.send(:remove_const, :ApplicationMailer)
    error = assert_raises(ArgumentError) { issue(password_user("base-from"), :login) }
    assert_match(/From address/, error.message)
    assert_empty ActionMailer::Base.deliveries
  ensure
    Object.const_set(:ApplicationMailer, mailer) unless defined?(ApplicationMailer)
    ApplicationMailer.default from: previous if defined?(ApplicationMailer)
  end

  test "a login code sends one email and no push delivery" do
    user = password_user("push")
    result = issue(user, :login)

    assert_equal 1, ActionMailer::Base.deliveries.size
    notification_ids = RecordingStudioNotifications::Notification.where(recipient: user).ids
    refute RecordingStudioNotifications::Delivery.where(notification_id: notification_ids, channel: "push").exists?
    assert_code_stays_out_of_storage(result.challenge.decrypt_delivery_code!)
  end

  test "the delivered event fires when the mail is sent and omits the code" do
    user = password_user("instrument")
    payloads = []
    subscriber = ActiveSupport::Notifications.subscribe("otp.delivered.recording_studio_user") do |event|
      payloads << event.payload
    end
    result = issue(user, :login)
    code = result.challenge.decrypt_delivery_code!

    assert_equal [result.challenge.id], payloads.map { |payload| payload[:challenge_id] }
    refute_includes payloads.to_json, code
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber) if subscriber
  end

  test "a denied recipient sends nothing" do
    confirmed = password_user("already")
    registration = RecordingStudioUser::OtpChallenge.issue_for!(user: confirmed, purpose: "registration")
    unconfirmed = unconfirmed_user("pending-login")
    login = RecordingStudioUser::OtpChallenge.issue_for!(user: unconfirmed, purpose: "login")
    disabled = password_user("disabled")

    deliver_code(:registration_otp, registration.id)
    deliver_code(:login_otp, login.id)
    with_disabled_email(disabled.email) do
      result = RecordingStudioUser.request_otp!(email: disabled.email, purpose: :login, request: nil, session: nil)
      assert result.suppressed?
    end
    assert_equal false, RecordingStudioUser::SignInLink.deliver!(nil)
    deliver_link(nil, "raw-token", nil)

    assert_empty ActionMailer::Base.deliveries
    assert_nil RecordingStudioUser.otp_message(registration.id)
    assert_nil RecordingStudioUser.otp_message(login.id)
  end

  test "the wrong purpose or a spent challenge sends no code" do
    user = password_user("spent")
    login = RecordingStudioUser::OtpChallenge.issue_for!(user: user, purpose: "login")
    code = login.decrypt_delivery_code!

    deliver_code(:registration_otp, login.id)
    deliver_code(:login_otp, SecureRandom.uuid)
    login.update!(expires_at: 1.minute.ago)
    deliver_code(:login_otp, login.id)
    assert_nil RecordingStudioUser.otp_message(login.id)

    login.consume!
    deliver_code(:login_otp, login.id)
    revoked = RecordingStudioUser::OtpChallenge.issue_for!(user: user, purpose: "login")
    revoked.revoke!
    deliver_code(:login_otp, revoked.id)

    assert_empty ActionMailer::Base.deliveries
    assert_code_stays_out_of_storage(code)
    assert_nil RecordingStudioUser.otp_message(login.id)
  end

  test "a rate-limited request sends nothing" do
    email = unique_email("throttled")
    digest = RecordingStudioUser::Services::OtpRateLimiter.email_key(email)
    RecordingStudioUser::Services::OtpRateLimiter.allow_request!(scope: :issue, key: digest, type: :email)

    result = RecordingStudioUser.request_otp!(email: email, purpose: :registration, request: nil, session: nil)

    assert result.throttled?
    assert_empty ActionMailer::Base.deliveries
    assert_nil User.find_by(email: email)
  end

  test "sign-in link email contains the link and stores only the digest" do
    user = password_user("link")
    log = StringIO.new
    with_log(log) do
      assert RecordingStudioUser::SignInLink.deliver!(user)
    end
    mail = ActionMailer::Base.deliveries.last
    token = token_from(mail)
    link = RecordingStudioUser::SignInLink.find_by!(user: user, consumed_at: nil)

    assert_equal [user.email], mail.to
    assert_equal ["from@example.com"], mail.from
    assert_equal I18n.t("recording_studio_user.otp.sign_in_heading", app_name: app_name), mail.subject
    assert_includes mail.text_part.body.to_s, token
    assert_equal 1, mail.html_part.body.to_s.scan(token).size
    assert_includes mail.html_part.body.to_s, "href="
    assert_includes mail.text_part.body.to_s, I18n.t("recording_studio_user.auth.sign_in_link.intro")
    assert_includes mail.html_part.body.to_s, I18n.t("recording_studio_user.auth.sign_in_link.intro")
    assert_includes mail.html_part.body.to_s, I18n.t("recording_studio_user.auth.sign_in_link.button")
    assert_includes mail.text_part.body.to_s, "#{RecordingStudioUser.config.mount_path}/auth/sign_in/link"
    assert_includes mail.html_part.body.to_s, "#{RecordingStudioUser.config.mount_path}/auth/sign_in/link"
    assert_mail_copy(mail, "recording_studio_user.auth.sign_in_link.expires_in_minutes")
    refute_includes link.attributes.to_json, token
    assert_equal RecordingStudioUser::SignInLink.digest(token), link.token_digest
    refute_includes log.string, token
    refute_includes log.string, "sign_in_token"
    assert_token_absent_from_notifications(token)
  end

  test "a spent or mismatched sign-in link sends nothing and a failed send logs the class only" do
    user = password_user("bad-link")
    other = password_user("other-link")
    raw, link = RecordingStudioUser::SignInLink.issue!(user)
    ActionMailer::Base.deliveries.clear

    deliver_link(other.id, raw, link.id)
    link.update!(consumed_at: Time.current)
    deliver_link(user.id, raw, link.id)
    assert_empty ActionMailer::Base.deliveries

    fresh_user = password_user("missing-host")
    log = StringIO.new
    with_log(log) do
      without_mail_host do
        assert_equal false, RecordingStudioUser::SignInLink.deliver!(fresh_user)
      end
    end

    assert_match(/RecordingStudioUser sign-in link email failed: \S+\z/, log.string.strip)
    refute_includes log.string, "sign_in_token"
    refute_match(/token/i, log.string)
  end

  test "email change code is mailed to the normalized new address" do
    user = password_user("email-change-mail")
    result = RecordingStudioUser::Services::IssueOtp.call(
      user: user,
      purpose: "email_change",
      target_email: "  Next.User@Example.com "
    )
    code = result.challenge.decrypt_delivery_code!
    mail = ActionMailer::Base.deliveries.last

    assert result.issued?
    assert_equal "next.user@example.com", result.challenge.target_email
    assert_equal ["next.user@example.com"], mail.to
    assert_equal I18n.t("recording_studio_user.otp.email_change_heading", app_name: app_name), mail.subject
    assert_code_mail(mail, code, "recording_studio_user.otp.email_change_intro")
    refute_includes mail.text_part.body.to_s, user.email
    refute_includes result.challenge.attributes.except("delivery_code_ciphertext").to_json, code
  end

  test "password change code is mailed to the current address" do
    user = password_user("password-change-mail")
    result = RecordingStudioUser::Services::IssueOtp.call(user: user, purpose: "password_change")
    code = result.challenge.decrypt_delivery_code!
    mail = ActionMailer::Base.deliveries.last

    assert result.issued?
    assert_nil result.challenge.target_email
    assert_equal [user.email], mail.to
    assert_equal I18n.t("recording_studio_user.otp.password_change_heading", app_name: app_name), mail.subject
    assert_code_mail(mail, code, "recording_studio_user.otp.password_change_intro")
    refute_includes result.challenge.attributes.except("delivery_code_ciphertext").to_json, code
  end

  test "the account is told when a password is changed or set and gets no code" do
    user = password_user("password-notice")

    RecordingStudioUser::AuthMailer.deliver(RecordingStudioUser::AuthMailer.password_changed(user.id, :changed))
    changed = ActionMailer::Base.deliveries.last
    changed_text = changed.text_part.body.to_s

    assert_equal [user.email], changed.to
    assert_equal I18n.t("recording_studio_user.profile.password_changed.changed_heading"), changed.subject
    assert_includes changed_text, I18n.t("recording_studio_user.profile.password_changed.changed_intro")
    assert_includes changed_text, I18n.t("recording_studio_user.profile.password_changed.unrequested")
    refute_includes changed_text, "This code expires"
    refute_match(/\b\d{6}\b/, changed_text)

    ActionMailer::Base.deliveries.clear
    RecordingStudioUser::AuthMailer.deliver(RecordingStudioUser::AuthMailer.password_changed(user.id, :set))
    set_mail = ActionMailer::Base.deliveries.last

    assert_equal I18n.t("recording_studio_user.profile.password_changed.set_heading"), set_mail.subject
    assert_includes set_mail.text_part.body.to_s, I18n.t("recording_studio_user.profile.password_changed.set_intro")

    ActionMailer::Base.deliveries.clear
    delivery = RecordingStudioUser::AuthMailer.password_changed(nil, :changed)
    assert_kind_of ActionMailer::Base::NullMail, delivery.message
    assert_empty ActionMailer::Base.deliveries
  end

  test "the previous address is told the email changed and gets no code" do
    user = password_user("changed-notice")
    previous = user.email
    user.update_columns(email: unique_email("now"))

    RecordingStudioUser::AuthMailer.deliver(RecordingStudioUser::AuthMailer.email_changed(user.id, previous))
    mail = ActionMailer::Base.deliveries.last
    text = mail.text_part.body.to_s

    assert_equal [previous], mail.to
    assert_equal I18n.t("recording_studio_user.profile.email_changed.heading"), mail.subject
    assert_includes text, user.email
    assert_includes text, I18n.t("recording_studio_user.profile.email_changed.unrequested")
    refute_includes text, "This code expires"
    refute_match(/\b\d{6}\b/, text)

    ActionMailer::Base.deliveries.clear
    delivery = RecordingStudioUser::AuthMailer.email_changed(user.id, user.reload.email)
    assert_kind_of ActionMailer::Base::NullMail, delivery.message
    assert_empty ActionMailer::Base.deliveries
  end

  private

  def issue(user, purpose)
    RecordingStudioUser::Services::IssueOtp.call(user: user, purpose: purpose)
  end

  def deliver_code(action, challenge_id)
    RecordingStudioUser::AuthMailer.deliver(RecordingStudioUser::AuthMailer.public_send(action, challenge_id))
  end

  def deliver_link(user_id, raw_token, link_id)
    RecordingStudioUser::AuthMailer.deliver(
      RecordingStudioUser::AuthMailer.sign_in_link(user_id, raw_token, link_id)
    )
  end

  def unique_email(label)
    "#{label}-#{SecureRandom.hex(4)}@example.com"
  end

  def password_user(label, confirm: true)
    RecordingStudioUser.create_user!(
      email: unique_email(label),
      password: "Password123!",
      first_name: "Mail",
      last_name: "Test",
      time_zone: "UTC",
      confirm: confirm
    )
  end

  def unconfirmed_user(label)
    RecordingStudioUser.create_unconfirmed_user!(email: unique_email(label))
  end

  def set_locale(user, locale)
    RecordingStudioUser.record_profile!(
      user,
      actor: user,
      first_name: "Mail",
      last_name: "Test",
      time_zone: "UTC",
      additional_profile_attributes: { "locale" => locale }
    )
  end

  def assert_code_mail(mail, code, intro_key)
    shown = RecordingStudioUser::OtpChallenge.display_code(code)
    dashed = "#{code[0, 3]}-#{code[3, 3]}"
    assert_equal code, shown
    assert_includes mail.text_part.body.to_s, shown
    assert_includes mail.html_part.body.to_s, shown
    assert_includes mail.html_part.body.to_s, ">#{code}<"
    refute_includes mail.text_part.body.to_s, dashed
    refute_includes mail.html_part.body.to_s, dashed
    assert_includes mail.text_part.body.to_s, I18n.t(intro_key)
    assert_includes mail.html_part.body.to_s, I18n.t(intro_key)
    assert_mail_copy(mail, "recording_studio_user.otp.expires_in_minutes")
    assert_includes mail.html_part.body.to_s, 'role="presentation"'
    assert_includes mail.html_part.body.to_s, "--surface-muted-background-color"
    refute_includes mail.html_part.body.to_s, "<style"
    refute_includes mail.html_part.body.to_s, "border:1px"
  end

  def assert_mail_copy(mail, expiry_key)
    minutes = (RecordingStudioUser.config.otp_expires_in / 60).to_i
    expiry = I18n.t(expiry_key, minutes: minutes)
    unrequested = I18n.t("recording_studio_user.otp.unrequested")
    text = mail.text_part.body.to_s
    assert_includes text, I18n.t("recording_studio_user.otp.greeting")
    assert_includes text, expiry
    assert_includes text, unrequested
    refute_includes text, "#{app_name} Team"
    html = mail.html_part.body.to_s
    assert_includes html, I18n.t("recording_studio_user.otp.greeting")
    assert_includes html, expiry
    assert_includes html, ERB::Util.html_escape(unrequested)
    refute_includes html, "#{app_name} Team"
  end

  def app_name
    RecordingStudioUser::AuthMailer.app_name
  end

  def token_from(mail)
    mail.text_part.body.to_s[/sign_in_token=([^&\s]+)/, 1]
  end

  def assert_code_stays_out_of_storage(code)
    RecordingStudioNotifications::Notification.find_each do |row|
      refute_includes notification_blob(row), code
    end
  end

  def assert_token_absent_from_notifications(token)
    RecordingStudioNotifications::Notification.find_each do |row|
      refute_includes notification_blob(row), token
    end
    refute RecordingStudioNotifications::Notification.exists?(notification_type: "sign_in_link")
  end

  def notification_blob(row)
    [row.title, row.body, row.title_key, row.body_key, row.url, row.params, row.metadata].to_json
  end

  def with_log(io)
    logger = ActiveSupport::Logger.new(io)
    previous_rails = Rails.logger
    previous_mailer = ActionMailer::Base.logger
    Rails.logger = logger
    ActionMailer::Base.logger = logger
    yield
  ensure
    Rails.logger = previous_rails
    ActionMailer::Base.logger = previous_mailer
  end

  def without_mail_host
    mailer = Rails.application.config.action_mailer.default_url_options
    routes = Rails.application.routes.default_url_options
    previous_mailer = mailer[:host]
    previous_routes = routes[:host]
    mailer.delete(:host)
    routes.delete(:host)
    yield
  ensure
    mailer[:host] = previous_mailer
    routes[:host] = previous_routes
  end

  def with_disabled_email(email)
    User.class_eval do
      alias_method :active_for_authentication_without_mailer_test, :active_for_authentication?
      define_method(:active_for_authentication?) do
        return false if self.email == email

        active_for_authentication_without_mailer_test
      end
    end
    yield
  ensure
    User.class_eval do
      alias_method :active_for_authentication?, :active_for_authentication_without_mailer_test
      remove_method :active_for_authentication_without_mailer_test
    end
  end
end
