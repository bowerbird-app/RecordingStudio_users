# frozen_string_literal: true

require "rails/generators"
require "rails/generators/active_record"

module RecordingStudioUser
  module Generators
    class MigrationsGenerator < Rails::Generators::Base
      include ActiveRecord::Generators::Migration

      source_root File.expand_path("templates", __dir__)

      desc "Copies RecordingStudioUser People, Profile, Identity, and OTP tables into the host application."

      class_option :skip_existing,
                   type: :boolean,
                   default: true,
                   desc: "Do not create a second copy of an engine migration"

      MIGRATIONS = {
        "create_recording_studio_user_people_and_profiles" => "create_recording_studio_user_people_and_profiles.rb.tt",
        "restore_recording_studio_user_identities" => "restore_recording_studio_user_identities.rb.tt",
        "add_registered_with_to_users" => "add_registered_with_to_users.rb.tt",
        "add_devise_confirmable_to_users" => "add_devise_confirmable_to_users.rb.tt",
        "create_recording_studio_user_otp_challenges" => "create_recording_studio_user_otp_challenges.rb.tt",
        "add_target_email_to_recording_studio_user_otp_challenges" =>
          "add_target_email_to_recording_studio_user_otp_challenges.rb.tt",
        "add_open_otp_challenge_index" => "add_open_otp_challenge_index.rb.tt",
        "create_recording_studio_user_sign_in_lockouts" => "create_recording_studio_user_sign_in_lockouts.rb.tt",
        "create_recording_studio_user_sign_in_links" => "create_recording_studio_user_sign_in_links.rb.tt",
        "allow_blank_profile_surname_and_time_zone" => "allow_blank_profile_surname_and_time_zone.rb.tt",
        "add_pending_profile_attributes_to_users" => "add_pending_profile_attributes_to_users.rb.tt",
        "add_invited_at_to_users" => "add_invited_at_to_users.rb.tt",
        "add_description_to_recording_studio_user_profiles" =>
          "add_description_to_recording_studio_user_profiles.rb.tt",
        "add_phone_to_recording_studio_user_profiles" =>
          "add_phone_to_recording_studio_user_profiles.rb.tt",
        "add_remember_token_to_users" => "add_remember_token_to_users.rb.tt"
      }.freeze

      def copy_migrations
        MIGRATIONS.each do |basename, template|
          if options[:skip_existing] && migration_already_exists?(basename)
            say "skip #{basename}.rb (already exists)", :yellow
            next
          end

          migration_template template, "db/migrate/#{basename}.rb"
        end
      end

      private

      def migration_already_exists?(basename)
        Dir.glob(File.join(destination_root, "db/migrate", "*_#{basename}.rb")).any?
      end

      def people_profiles_migration_exists?
        migration_already_exists?("create_recording_studio_user_people_and_profiles")
      end

      def identities_migration_exists?
        migration_already_exists?("restore_recording_studio_user_identities")
      end
    end
  end
end
