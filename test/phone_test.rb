# frozen_string_literal: true

require "test_helper"

class PhoneTest < Minitest::Test
  def setup
    @previous = RecordingStudioUser.config.profile_phone_enabled
  end

  def teardown
    RecordingStudioUser.config.profile_phone_enabled = @previous
  end

  def test_normalizes_a_national_number_with_trunk_zero_punctuation
    normalized = RecordingStudioUser::Phone.normalize("au", "(0412) 345-678")

    assert_equal "AU", normalized.country
    assert_equal "+61412345678", normalized.e164
    assert_equal "412345678", RecordingStudioUser::Phone.input_value("AU", "+61412345678")
  end

  def test_normalizes_a_pasted_e164_number_for_the_selected_country
    normalized = RecordingStudioUser::Phone.normalize("AU", "+61 412 345 678")

    assert_equal "AU", normalized.country
    assert_equal "+61412345678", normalized.e164
  end

  def test_normalizes_a_pasted_00_prefix_and_infers_a_unique_country
    pasted = RecordingStudioUser::Phone.normalize("AU", "0061412345678")
    inferred = RecordingStudioUser::Phone.normalize(nil, "+81 90-1234-5678")

    assert_equal "+61412345678", pasted.e164
    assert_equal "JP", inferred.country
    assert_equal "+819012345678", inferred.e164
  end

  def test_keeps_the_italian_trunk_zero
    normalized = RecordingStudioUser::Phone.normalize("IT", "06 1234 5678")

    assert_equal "+390612345678", normalized.e164
    assert_equal "0612345678", RecordingStudioUser::Phone.input_value("IT", normalized.e164)
  end

  def test_rejects_unknown_short_and_mismatched_numbers
    assert_nil RecordingStudioUser::Phone.normalize("ZZ", "412345678")
    assert_nil RecordingStudioUser::Phone.normalize("AU", "12")
    assert_nil RecordingStudioUser::Phone.normalize("US", "+61412345678")
    assert_nil RecordingStudioUser::Phone.normalize(nil, "+61412345678")
    assert_nil RecordingStudioUser::Phone.normalize("AU", "")
  end

  def test_national_resubmit_matches_the_stored_e164
    stored = RecordingStudioUser::Phone.normalize("US", "(415) 555-2671")
    again = RecordingStudioUser::Phone.normalize("US", RecordingStudioUser::Phone.input_value("US", stored.e164))

    assert_equal "+14155552671", stored.e164
    assert_equal stored.e164, again.e164
  end

  def test_cast_flag_uses_the_last_checkbox_value
    assert_equal false, RecordingStudioUser::Phone.cast_flag("0")
    assert_equal true, RecordingStudioUser::Phone.cast_flag("1")
    assert_equal true, RecordingStudioUser::Phone.cast_flag(%w[0 1])
    assert_equal false, RecordingStudioUser::Phone.cast_flag(false)
  end

  def test_public_phone_for_respects_the_flag_and_the_switch
    profile = phone_profile(number: "+61412345678", shown: false)

    RecordingStudioUser.config.profile_phone_enabled = false
    assert_nil RecordingStudioUser.public_phone_for(profile)

    RecordingStudioUser.config.profile_phone_enabled = true
    assert_nil RecordingStudioUser.public_phone_for(profile)

    profile = phone_profile(number: "+61412345678", shown: true)
    assert_equal "+61412345678", RecordingStudioUser.public_phone_for(profile)
    assert_nil RecordingStudioUser.public_phone_for(phone_profile(number: nil, shown: true))
  end

  def test_filter_parameters_include_phone_number
    engine = File.read(File.expand_path("../lib/recording_studio_user/engine.rb", __dir__))

    assert_includes engine, "phone_number"
    assert_match(/filter_parameters \+= %i\[[^\]]*\bphone_number\b/m, engine)
    assert_match(/filter_parameters \+= %i\[[^\]]*\bchallenge_id\b/m, engine)
  end

  private

  def phone_profile(number:, shown:)
    Struct.new(:phone_number, :show_phone_number) do
      def show_phone_number?
        show_phone_number
      end
    end.new(number, shown)
  end
end
