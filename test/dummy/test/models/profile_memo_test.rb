# frozen_string_literal: true

require "test_helper"

class ProfileMemoTest < ActiveSupport::TestCase
  SQL_SKIP = /\A(?:BEGIN|COMMIT|ROLLBACK|SAVEPOINT|RELEASE)/i

  test "repeated names for one user run the profile queries once" do
    user = confirmed_user(first_name: "Ada", last_name: "Lovelace")
    RecordingStudioUser::ProfileMemo.reset

    once = profile_sql { user.display_name }
    assert_equal "Ada Lovelace", user.display_name
    assert_equal 2, once

    repeats = profile_sql do
      34.times do
        assert_equal "Ada Lovelace", user.display_name
        assert_equal "Ada Lovelace", RecordingStudioUser.display_name_for(User.find(user.id))
        assert_equal "Ada", RecordingStudioUser.profile_for(user).first_name
        assert RecordingStudioUser.profile_recording_for(user)
      end
    end

    assert_equal 0, repeats
  end

  test "each user pays for one lookup and a later request pays again" do
    ada = confirmed_user(first_name: "Ada", last_name: "Lovelace")
    grace = confirmed_user(first_name: "Grace", last_name: "Hopper")
    RecordingStudioUser::ProfileMemo.reset

    both = profile_sql do
      assert_equal "Ada Lovelace", ada.display_name
      assert_equal "Grace Hopper", grace.display_name
    end
    again = profile_sql do
      assert_equal "Ada Lovelace", RecordingStudioUser.display_name_for(ada)
      assert_equal "Grace Hopper", RecordingStudioUser.profile_for(grace).then { |profile| "#{profile.first_name} #{profile.last_name}" }
    end

    assert_equal 4, both
    assert_equal 0, again

    RecordingStudioUser::ProfileMemo.reset
    fresh_request = profile_sql { assert_equal "Ada Lovelace", ada.display_name }
    assert_equal 2, fresh_request
  end

  test "a user with no profile is remembered as missing and still falls back to email" do
    user = User.create!(
      email: "no-profile-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    RecordingStudioUser::ProfileMemo.reset

    lookups = profile_sql do
      5.times do
        assert_nil RecordingStudioUser.profile_for(user)
        assert_nil RecordingStudioUser.profile_recording_for(user)
        assert_equal user.email, user.display_name
      end
    end

    assert_equal 1, lookups
  end

  test "a blank user does not query" do
    nameless = Struct.new(:email, :id).new("ada@example.com", nil)

    assert_equal 0, profile_sql { assert_equal "ada@example.com", RecordingStudioUser.display_name_for(nameless) }
  end

  test "record_profile! in the same request replaces the remembered name" do
    user = confirmed_user(first_name: "Original", last_name: "Name")
    assert_equal "Original Name", user.display_name

    updated = RecordingStudioUser.record_profile!(
      user,
      first_name: "Revised",
      last_name: "Name",
      time_zone: "UTC"
    ).recordable

    assert_equal updated.id, RecordingStudioUser.profile_for(user).id
    assert_equal "Revised Name", user.display_name
    assert_equal "Revised Name", RecordingStudioUser.display_name_for(User.find(user.id))

    repeats = profile_sql { 8.times { assert_equal "Revised Name", user.display_name } }
    assert_equal 0, repeats
  end

  test "a write inside a nested request replaces the name remembered outside it" do
    user = confirmed_user(first_name: "Original", last_name: "Name")
    assert_equal "Original Name", user.display_name

    Rails.application.executor.wrap do
      RecordingStudioUser.record_profile!(
        user,
        first_name: "Nested",
        last_name: "Name",
        time_zone: "UTC"
      )
    end

    assert_equal "Nested Name", user.display_name
    assert_equal "Nested Name", RecordingStudioUser.display_name_for(User.find(user.id))
  end

  test "a direct revise in the same request replaces the remembered name" do
    user = confirmed_user(first_name: "Original", last_name: "Name")
    assert_equal "Original Name", user.display_name
    recording = RecordingStudioUser.profile_recording_for(user)

    RecordingStudioUser.people_root.revise(recording, actor: user) do |profile|
      profile.first_name = "Direct"
    end

    assert_equal "Direct", RecordingStudioUser.profile_for(User.find(user.id)).first_name
    assert_equal "Direct Name", user.display_name
  end

  test "revert in the same request restores the earlier snapshot" do
    user = confirmed_user(first_name: "Original", last_name: "Name")
    original = RecordingStudioUser.profile_for(user)
    recording = RecordingStudioUser.profile_recording_for(user)
    assert_equal "Original Name", user.display_name

    RecordingStudioUser.record_profile!(user, first_name: "Revised", last_name: "Name", time_zone: "UTC")
    assert_equal "Revised Name", user.display_name

    RecordingStudioUser.people_root.revert(recording, to_recordable: original, actor: user)

    assert_equal original.id, RecordingStudioUser.profile_for(user).id
    assert_equal "Original Name", user.display_name
  end

  test "a profile recorded after a miss is visible in the same request" do
    user = User.create!(
      email: "later-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      password_confirmation: "Password123!"
    )
    user.skip_confirmation!
    user.save!
    RecordingStudioUser::ProfileMemo.reset
    assert_nil RecordingStudioUser.profile_for(user)

    RecordingStudioUser.people_root.record(RecordingStudioUser::Profile, actor: user) do |profile|
      profile.user_id = user.id
      profile.first_name = "Grace"
      profile.last_name = "Hopper"
      profile.time_zone = "UTC"
    end

    assert_equal "Grace Hopper", user.display_name
    assert_equal "Grace", RecordingStudioUser.profile_for(user).first_name
  end

  private

  def confirmed_user(first_name:, last_name:)
    RecordingStudioUser.create_user!(
      email: "memo-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: first_name,
      last_name: last_name,
      time_zone: "UTC",
      confirm: true
    )
  end

  def profile_sql(&block)
    count = 0
    callback = lambda do |_name, _start, _finish, _id, payload|
      sql = payload[:sql].to_s
      next if payload[:name] == "SCHEMA" || sql.match?(SQL_SKIP)
      next unless sql.include?("recording_studio_user_profiles") || sql.include?("recording_studio_recordings")

      count += 1
    end
    ActiveSupport::Notifications.subscribed(callback, "sql.active_record", &block)
    count
  end
end
