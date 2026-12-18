# frozen_string_literal: true

module RecordingStudioUser
  # Turns a country code plus a typed number into E.164.
  # Country names and dial codes come from FlatPack::PhoneCountries.
  module Phone
    E164 = /\A\+[1-9]\d{6,14}\z/
    # Italy and Vatican keep the national trunk 0 in the international form.
    KEEP_TRUNK_ZERO = %w[39].freeze
    Normalized = Data.define(:country, :e164)

    module_function

    def normalize(country_code, raw)
      country, dial, national = parts_for(country_code, raw)
      return if national.blank?

      e164 = "+#{dial}#{national}"
      return unless e164.match?(E164)

      Normalized.new(country: country.code, e164: e164)
    end

    def parts_for(country_code, raw)
      kind, digits = split_digits(raw)
      return if digits.blank?
      return international_parts(country_code, digits) if kind == :international

      national_parts(country_code, digits)
    end

    def international_parts(country_code, digits)
      dial = longest_dial(digits)
      country = dial.present? ? country_for_dial(country_code, dial) : nil
      return if country.nil?

      [country, dial, strip_trunk(digits[dial.length..], dial).presence]
    end

    def national_parts(country_code, digits)
      country = find_country(country_code)
      return if country.nil?

      [country, country.dial, strip_trunk(digits, country.dial).presence]
    end

    # National digits for the phone field. Submitting them again with the
    # same country stores the same E.164.
    def input_value(country_code, raw)
      return if raw.blank?

      normalized = normalize(country_code, raw)
      return raw.to_s.strip unless normalized

      national_digits(normalized.country, normalized.e164)
    end

    def national_digits(country_code, e164)
      digits = e164.to_s.delete_prefix("+")
      country = find_country(country_code)
      return digits if country.nil? || !digits.start_with?(country.dial)

      digits[country.dial.length..]
    end

    def find_country(code)
      text = code.to_s.strip.upcase
      return if text.blank? || !text.match?(/\A[A-Z]{2}\z/)

      countries&.find(text)
    end

    def cast_flag(value)
      value = value.last if value.is_a?(Array)
      ActiveModel::Type::Boolean.new.cast(value)
    end

    def countries
      return FlatPack::PhoneCountries if defined?(FlatPack::PhoneCountries)

      require "flat_pack/phone_countries"
      FlatPack::PhoneCountries
    rescue LoadError
      nil
    end

    def split_digits(raw)
      compact = raw.to_s.strip.gsub(/[^\d+]/, "")
      if compact.start_with?("+")
        [:international, compact.gsub(/\D/, "")]
      elsif compact.start_with?("00")
        [:international, compact.sub(/\A00/, "")]
      else
        [:national, compact.gsub(/\D/, "")]
      end
    end

    def longest_dial(digits)
      list = countries&.all
      return if list.blank?

      list.map(&:dial).uniq.select { |dial| dial.present? && digits.start_with?(dial) }.max_by(&:length)
    end

    def country_for_dial(country_code, dial)
      if country_code.present?
        country = find_country(country_code)
        country if country&.dial == dial
      else
        matches = countries.all.select { |country| country.dial == dial }
        matches.first if matches.one?
      end
    end

    def strip_trunk(national, dial)
      body = national.to_s
      return body unless body.start_with?("0")
      return body if KEEP_TRUNK_ZERO.include?(dial)

      body.sub(/\A0/, "")
    end
  end
end
