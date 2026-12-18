# frozen_string_literal: true

require "test_helper"

class RememberSignInTest < Minitest::Test
  def setup
    @configuration = RecordingStudioUser.config
    @previous = @configuration.remember_me_on_sign_in
  end

  def teardown
    @configuration.remember_me_on_sign_in = @previous
  end

  def test_passwordless_user_without_a_remember_token_column_is_skipped
    @configuration.remember_me_on_sign_in = true
    user = RememberDouble.new(encrypted_password: "")

    refute RecordingStudioUser::RememberSignIn.eligible?(user)

    RecordingStudioUser::RememberSignIn.apply!(user)
    assert_nil user.remember_me
  end

  def test_password_user_without_a_remember_token_column_is_remembered
    @configuration.remember_me_on_sign_in = true
    user = RememberDouble.new(encrypted_password: "digest")

    assert RecordingStudioUser::RememberSignIn.eligible?(user)

    RecordingStudioUser::RememberSignIn.apply!(user)
    assert user.remember_me
  end

  def test_passwordless_user_with_a_remember_token_column_is_remembered
    @configuration.remember_me_on_sign_in = true
    user = RememberDouble.new(encrypted_password: "", remember_token: nil)

    assert RecordingStudioUser::RememberSignIn.eligible?(user)
  end

  def test_flag_off_skips_every_account
    @configuration.remember_me_on_sign_in = false
    user = RememberDouble.new(encrypted_password: "digest", remember_token: "old")

    refute RecordingStudioUser::RememberSignIn.eligible?(user)
    RecordingStudioUser::RememberSignIn.apply!(user)
    assert_nil user.remember_me
  end

  def test_false_string_turns_the_flag_off
    fresh = RecordingStudioUser::Configuration.new

    fresh.remember_me_on_sign_in = "false"

    refute_predicate fresh, :remember_me_on_sign_in?
  end

  def test_clear_password_drops_the_remember_token
    user = RememberDouble.new(
      encrypted_password: "digest",
      remember_created_at: Time.now,
      remember_token: "old-token"
    )

    RecordingStudioUser::PasswordConfirmation.clear_password!(user)

    assert_equal "", user.encrypted_password
    assert_nil user.remember_created_at
    assert_nil user.remember_token
  end

  def test_sign_in_params_do_not_permit_remember_me
    source = File.read(
      File.expand_path(
        "../app/controllers/recording_studio_user/auth/sessions_controller.rb",
        __dir__
      )
    )

    refute_includes source, ":remember_me"
  end

  def test_logs_filter_remember_token
    source = File.read(File.expand_path("../lib/recording_studio_user/engine.rb", __dir__))

    assert_includes source, "remember_token"
  end
end

class RememberDouble
  attr_accessor :encrypted_password, :remember_me, :remember_created_at

  def initialize(encrypted_password:, remember_token: :missing, remember_created_at: nil)
    @encrypted_password = encrypted_password
    @remember_created_at = remember_created_at
    return if remember_token == :missing

    @remember_token = remember_token
    define_singleton_method(:remember_token) { @remember_token }
    define_singleton_method(:remember_token=) { |value| @remember_token = value }
  end
end
