# frozen_string_literal: true

module RecordingStudioUser
  module AuthMailCopy
    module_function

    def lines(heading_key, intro_key, expiry_key, app_name:, minutes:)
      {
        heading: I18n.t("recording_studio_user.#{heading_key}", app_name: app_name),
        greeting: I18n.t("recording_studio_user.otp.greeting"),
        intro: I18n.t("recording_studio_user.#{intro_key}"),
        expiry: I18n.t("recording_studio_user.#{expiry_key}", minutes: minutes),
        unrequested: I18n.t("recording_studio_user.otp.unrequested"),
        sign_off: I18n.t("recording_studio_user.otp.sign_off", app_name: app_name)
      }
    end

    def text(lines, middle)
      [
        lines[:heading], lines[:greeting], lines[:intro], middle,
        lines[:expiry], lines[:unrequested], lines[:sign_off]
      ].join("\n\n")
    end
  end
end
