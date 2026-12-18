# frozen_string_literal: true

require "test_helper"
require "fileutils"
require "tmpdir"
require "generators/recording_studio_user/migrations/migrations_generator"

class MigrationsGeneratorTest < Minitest::Test
  def test_template_creates_people_and_profile_tables
    template = File.read(
      File.expand_path(
        "../lib/generators/recording_studio_user/migrations/templates/" \
        "create_recording_studio_user_people_and_profiles.rb.tt",
        __dir__
      )
    )

    assert_includes template, "create_table :recording_studio_user_people"
    assert_includes template, "create_table :recording_studio_user_profiles"
    assert_includes template, "t.uuid :user_id, null: false"
    assert_includes template, "t.string :first_name, null: false"
    assert_includes template, "t.string :last_name, null: false"
    assert_includes template, "t.string :time_zone, null: false, default: \"UTC\""
    assert_includes template, "t.jsonb :additional_profile_attributes"
    refute_includes template, "t.timestamps"
    assert_includes template, "add_foreign_key :recording_studio_user_profiles, :users"
  end

  def test_restore_template_creates_identities_table_only_when_missing
    template = File.read(
      File.expand_path(
        "../lib/generators/recording_studio_user/migrations/templates/" \
        "restore_recording_studio_user_identities.rb.tt",
        __dir__
      )
    )

    assert_includes template, "class RestoreRecordingStudioUserIdentities"
    assert_includes template, "create_identities_table unless table_exists?(:recording_studio_user_identities)"
    assert_includes template, "create_table :recording_studio_user_identities"
    assert_includes template, "t.uuid :user_id, null: false"
    assert_includes template, "t.string :provider, :uid, null: false"
    assert_includes template, "t.string :email"
    assert_includes template, "index_exists?(:recording_studio_user_identities, %i[provider uid], unique: true)"
    assert_includes template, "index_exists?(:recording_studio_user_identities, %i[user_id provider], unique: true)"
    assert_includes template, "foreign_key_exists?(:recording_studio_user_identities, :users, column: :user_id)"
    refute_includes template, "oauth_token"
  end

  def test_generator_skips_when_the_host_already_has_the_migration
    generator = RecordingStudioUser::Generators::MigrationsGenerator.new([], { skip_existing: true })
    Dir.mktmpdir do |dir|
      FileUtils.mkdir_p(File.join(dir, "db/migrate"))
      File.write(
        File.join(dir, "db/migrate/20260821000000_create_recording_studio_user_people_and_profiles.rb"),
        "# existing\n"
      )
      File.write(
        File.join(dir, "db/migrate/20260831000000_restore_recording_studio_user_identities.rb"),
        "# existing\n"
      )
      generator.destination_root = dir
      capture_io { generator.copy_migrations }

      people = Dir.glob(File.join(dir, "db/migrate", "*create_recording_studio_user_people_and_profiles.rb"))
      identities = Dir.glob(File.join(dir, "db/migrate", "*restore_recording_studio_user_identities.rb"))
      copied = Dir.glob(File.join(dir, "db/migrate", "*.rb"))

      assert_equal 1, people.size
      assert_equal 1, identities.size
      assert_equal "# existing\n", File.read(people.first)
      assert_equal "# existing\n", File.read(identities.first)
      assert_operator copied.size, :>, 2
    end
  end

  def test_registered_with_migration_template
    template = File.read(
      File.expand_path(
        "../lib/generators/recording_studio_user/migrations/templates/add_registered_with_to_users.rb.tt",
        __dir__
      )
    )

    assert_includes template, "registered_with"
    assert_includes template, "users_registered_with_check"
    assert_includes template, "UPDATE users SET registered_with = 'password'"
    assert_includes template, "rename_column :users, :authentication_method, :registered_with"
    refute_includes template, "add_column :users, :authentication_method"
  end

  def test_confirmable_backfill_migration_template
    template = File.read(
      File.expand_path(
        "../lib/generators/recording_studio_user/migrations/templates/add_devise_confirmable_to_users.rb.tt",
        __dir__
      )
    )

    assert_includes template, "confirmation_token"
    assert_includes template, "confirmed_at"
    assert_includes template, "UPDATE users SET confirmed_at = CURRENT_TIMESTAMP"
  end

  def test_otp_challenges_migration_template
    template = File.read(
      File.expand_path(
        "../lib/generators/recording_studio_user/migrations/templates/" \
        "create_recording_studio_user_otp_challenges.rb.tt",
        __dir__
      )
    )

    assert_includes template, "create_table :recording_studio_user_otp_challenges"
    assert_includes template, "code_digest"
    assert_includes template, "target_email"
    assert_includes template, "delivery_code_ciphertext"
    assert_includes template, "expires_at"
    assert_includes template, "index_rs_user_otp_challenges_open_purpose"
    assert_includes template, "consumed_at IS NULL AND revoked_at IS NULL"
  end

  def test_target_email_migration_is_idempotent
    template = File.read(
      File.expand_path(
        "../lib/generators/recording_studio_user/migrations/templates/" \
        "add_target_email_to_recording_studio_user_otp_challenges.rb.tt",
        __dir__
      )
    )

    assert_includes template, "column_exists?(:recording_studio_user_otp_challenges, :target_email)"
    assert_includes template, "add_column :recording_studio_user_otp_challenges, :target_email, :string"
    assert_includes template, "if_exists: true"
  end

  def test_open_otp_challenge_index_migration_is_idempotent
    template = File.read(
      File.expand_path(
        "../lib/generators/recording_studio_user/migrations/templates/add_open_otp_challenge_index.rb.tt",
        __dir__
      )
    )

    assert_includes template, "index_exists?"
    assert_includes template, "index_rs_user_otp_challenges_open_purpose"
    assert_includes template, "consumed_at IS NULL AND revoked_at IS NULL"
  end

  def test_sign_in_lockout_migration_template
    template = File.read(
      File.expand_path(
        "../lib/generators/recording_studio_user/migrations/templates/" \
        "create_recording_studio_user_sign_in_lockouts.rb.tt",
        __dir__
      )
    )

    assert_includes template, "create_table :recording_studio_user_password_failures"
    assert_includes template, "create_table :recording_studio_user_sign_in_locks"
    assert_includes template, "t.string :kind, null: false"
    assert_includes template, "t.datetime :locked_at, null: false"
    assert_includes template, "t.datetime :notified_at"
    assert_includes template, "index_rs_user_password_failures_on_user_and_created_at"
    assert_includes template, "index_rs_user_sign_in_locks_on_user_kind_locked_at"
  end

  def test_sign_in_link_migration_template
    template = File.read(
      File.expand_path(
        "../lib/generators/recording_studio_user/migrations/templates/" \
        "create_recording_studio_user_sign_in_links.rb.tt",
        __dir__
      )
    )

    assert_includes template, "create_table :recording_studio_user_sign_in_links"
    assert_includes template, "t.string :token_digest, null: false"
    assert_includes template, "t.datetime :expires_at, null: false"
    assert_includes template, "t.datetime :consumed_at"
    assert_includes template, "index_rs_user_sign_in_links_on_token_digest"
    refute_includes template, "token,"
  end

  def test_blank_profile_surname_and_time_zone_migration_template
    template = File.read(
      File.expand_path(
        "../lib/generators/recording_studio_user/migrations/templates/" \
        "allow_blank_profile_surname_and_time_zone.rb.tt",
        __dir__
      )
    )

    assert_includes template, "class AllowBlankProfileSurnameAndTimeZone"
    assert_includes template, "change_column_null :recording_studio_user_profiles, :last_name, true"
    assert_includes template, "change_column_null :recording_studio_user_profiles, :time_zone, true"
  end

  def test_pending_profile_attributes_migration_template
    template = File.read(
      File.expand_path(
        "../lib/generators/recording_studio_user/migrations/templates/" \
        "add_pending_profile_attributes_to_users.rb.tt",
        __dir__
      )
    )

    assert_includes template, "class AddPendingProfileAttributesToUsers"
    assert_includes template, "column_exists?(:users, :pending_profile_attributes)"
    assert_includes template, "add_column :users, :pending_profile_attributes, :jsonb"
  end

  def test_description_migration_is_idempotent
    template = File.read(
      File.expand_path(
        "../lib/generators/recording_studio_user/migrations/templates/" \
        "add_description_to_recording_studio_user_profiles.rb.tt",
        __dir__
      )
    )

    assert_includes template, "class AddDescriptionToRecordingStudioUserProfiles"
    assert_includes template, "column_exists?(:recording_studio_user_profiles, :description)"
    assert_includes template, "add_column :recording_studio_user_profiles, :description, :text"
    assert_includes(
      RecordingStudioUser::Generators::MigrationsGenerator::MIGRATIONS,
      "add_description_to_recording_studio_user_profiles"
    )
  end

  def test_phone_migration_is_idempotent
    template = File.read(
      File.expand_path(
        "../lib/generators/recording_studio_user/migrations/templates/" \
        "add_phone_to_recording_studio_user_profiles.rb.tt",
        __dir__
      )
    )

    assert_includes template, "class AddPhoneToRecordingStudioUserProfiles"
    assert_includes template, "column_exists?(:recording_studio_user_profiles, :phone_country)"
    assert_includes template, "column_exists?(:recording_studio_user_profiles, :phone_number)"
    assert_includes template, "column_exists?(:recording_studio_user_profiles, :show_phone_number)"
    assert_includes template, "add_column :recording_studio_user_profiles, :phone_country, :string, limit: 2"
    assert_includes template, "add_column :recording_studio_user_profiles, :phone_number, :string"
    show_phone = "add_column :recording_studio_user_profiles, :show_phone_number, :boolean, null: false, default: false"
    assert_includes template, show_phone
    assert_includes(
      RecordingStudioUser::Generators::MigrationsGenerator::MIGRATIONS,
      "add_phone_to_recording_studio_user_profiles"
    )
  end

  def test_remember_token_migration_is_idempotent
    template = File.read(
      File.expand_path(
        "../lib/generators/recording_studio_user/migrations/templates/" \
        "add_remember_token_to_users.rb.tt",
        __dir__
      )
    )

    assert_includes template, "class AddRememberTokenToUsers"
    assert_includes template, "unless column_exists?(:users, :remember_token)"
    assert_includes template, "add_column :users, :remember_token, :string"
    assert_includes template, "return if index_exists?(:users, :remember_token)"
    assert_includes template, "add_index :users, :remember_token, unique: true"
    assert_includes(
      RecordingStudioUser::Generators::MigrationsGenerator::MIGRATIONS,
      "add_remember_token_to_users"
    )
  end

  def test_invited_at_migration_template
    template = File.read(
      File.expand_path(
        "../lib/generators/recording_studio_user/migrations/templates/add_invited_at_to_users.rb.tt",
        __dir__
      )
    )

    assert_includes template, "class AddInvitedAtToUsers"
    assert_includes template, "column_exists?(:users, :invited_at)"
    assert_includes template, "add_column :users, :invited_at, :datetime"
    assert_includes(
      RecordingStudioUser::Generators::MigrationsGenerator::MIGRATIONS,
      "add_invited_at_to_users"
    )
  end
end
