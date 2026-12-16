# frozen_string_literal: true

require "test_helper"
require "devise/test/integration_helpers"

class LocaleFlowTest < ActionDispatch::IntegrationTest
  include Devise::Test::IntegrationHelpers

  setup do
    @user = RecordingStudioUser.create_user!(
      email: "locale-flow-#{SecureRandom.hex(4)}@example.com",
      password: "Password123!",
      first_name: "Locale",
      last_name: "Flow",
      time_zone: "UTC",
      confirm: true
    )
  end

  test "dummy locale file supplies french recording_studio_user keys" do
    engine_fr = RecordingStudioUser::Engine.root.join("config/locales/fr.yml")
    dummy_fr = Rails.root.join("config/locales/fr.yml")

    refute File.exist?(engine_fr)
    assert File.exist?(dummy_fr)
    I18n.with_locale(:fr) do
      assert_equal "Utilisateur", I18n.t("recording_studio_user.profile.unnamed_user")
      assert_equal "Heureux de vous revoir", I18n.t("recording_studio_user.auth.login_title")
    end
  end

  test "host login_title override stays put in french" do
    RecordingStudioUser.config.login_title = "Sign in to Acme"

    get new_user_session_path, params: { locale: "fr" }

    assert_response :success
    assert_select "h2", text: "Sign in to Acme"
  ensure
    RecordingStudioUser.config.login_title = nil
  end

  test "sign in and profile render in French from the query string" do
    get new_user_session_path, params: { locale: "fr" }

    assert_response :success
    assert_select "h2", text: "Heureux de vous revoir"
    assert_select "a[href='#{new_user_session_path}/email']", text: "Continuer avec l'e-mail"
    assert_includes response.body, "Pas encore de compte ?"

    get "#{new_user_session_path}/email", params: { locale: "fr" }

    assert_select "button[type='submit']", text: "Continuer"

    sign_in @user
    get recording_studio_users.profile_path, params: { locale: "fr" }

    assert_response :success
    assert_includes response.body, "Mon profil"
    assert_select "a, button", text: "Modifier"

    get recording_studio_users.edit_profile_path, params: { locale: "fr" }

    assert_response :success
    assert_includes response.body, "Modifier le profil"
    assert_includes response.body, "Langue"
    assert_includes response.body, "Par défaut (English)"
    assert_select "button[type='submit']", text: "Enregistrer le profil"
  end

  test "signed-in profile locale switches dummy screens without a query string" do
    RecordingStudioUser.record_profile!(
      @user,
      actor: @user,
      first_name: "Locale",
      last_name: "Flow",
      time_zone: "UTC",
      additional_profile_attributes: { "locale" => "fr" }
    )
    sign_in @user

    get recording_studio_users.edit_profile_path

    assert_response :success
    assert_includes response.body, "Langue"
    assert_includes response.body, "Par défaut (English)"
    refute_includes response.body, "Use the site default"
    refute_includes response.body, "Default English"
  end

  test "a French query cookie keeps the verify screen after OTP post" do
    get "#{new_user_session_path}/otp", params: { locale: "fr" }

    assert_response :success
    assert_includes response.body, "Envoyer le code"

    post "#{new_user_session_path}/otp", params: { user: { email: "otp@admin.com" } }

    assert_redirected_to verify_user_session_path
    follow_redirect!
    assert_includes response.body, "Entrez votre code"
    assert_includes response.body, "Si un compte admissible existe"
  end

  test "profile updated flash renders in French" do
    sign_in @user
    patch "#{recording_studio_users.profile_path}?locale=fr", params: {
      user: { first_name: "Locale", last_name: "Flow", time_zone: "UTC" }
    }

    assert_redirected_to recording_studio_users.profile_path
    follow_redirect!
    assert_includes response.body, "Profil enregistré."
  end

  test "saving French on the profile flashes French even after an English cookie" do
    sign_in @user
    get recording_studio_users.edit_profile_path, params: { locale: "en" }

    assert_response :success
    assert_includes response.body, "Default English"

    patch recording_studio_users.profile_path, params: {
      user: { first_name: "Locale", last_name: "Flow", time_zone: "UTC", locale: "fr" }
    }

    assert_redirected_to recording_studio_users.profile_path
    follow_redirect!
    assert_includes response.body, "Profil enregistré."
    assert_includes response.body, "Mon profil"
    refute_includes response.body, "Profile updated."
  end
end
