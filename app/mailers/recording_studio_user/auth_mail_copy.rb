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
        unrequested: I18n.t("recording_studio_user.otp.unrequested")
      }
    end

    def text(lines, middle)
      [lines[:heading], lines[:greeting], lines[:intro], middle, lines[:expiry], lines[:unrequested]].join("\n\n")
    end

    def email_changed(email)
      lines = {
        heading: I18n.t("recording_studio_user.profile.email_changed.heading"),
        greeting: I18n.t("recording_studio_user.otp.greeting"),
        intro: I18n.t("recording_studio_user.profile.email_changed.intro", email: email),
        unrequested: I18n.t("recording_studio_user.profile.email_changed.unrequested")
      }
      lines.merge(body: [lines[:heading], lines[:greeting], lines[:intro], lines[:unrequested]].join("\n\n"))
    end

    def invite(url, app_name:)
      lines = {
        heading: I18n.t("recording_studio_user.invite.heading", app_name: app_name),
        greeting: I18n.t("recording_studio_user.otp.greeting"),
        intro: I18n.t("recording_studio_user.invite.intro"),
        unrequested: I18n.t("recording_studio_user.invite.unrequested")
      }
      body = [lines[:heading], lines[:greeting], lines[:intro], url, lines[:unrequested]].join("\n\n")
      lines.merge(url: url, body: body)
    end

    def password_changed(action)
      key = action.to_sym == :set ? "set" : "changed"
      lines = {
        heading: I18n.t("recording_studio_user.profile.password_changed.#{key}_heading"),
        greeting: I18n.t("recording_studio_user.otp.greeting"),
        intro: I18n.t("recording_studio_user.profile.password_changed.#{key}_intro"),
        unrequested: I18n.t("recording_studio_user.profile.password_changed.unrequested")
      }
      lines.merge(body: [lines[:heading], lines[:greeting], lines[:intro], lines[:unrequested]].join("\n\n"))
    end
  end
end
