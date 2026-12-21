# frozen_string_literal: true

module RecordingStudioUser
  class ImpersonationBanner < ViewComponent::Base
    def initialize(name:, stop_path:)
      @name = name
      @stop_path = stop_path
      super()
    end

    def call
      alert = FlatPack::Alert::Component.new(style: :warning, id: "recording-studio-user-impersonation-banner")
      helpers.render(alert) { helpers.safe_join([message, stop_button]) }
    end

    private

    def message
      helpers.tag.p(helpers.t("recording_studio_user.admin.impersonation.banner", name: @name))
    end

    def stop_button
      helpers.render(
        FlatPack::Button::Component.new(
          text: helpers.t("recording_studio_user.admin.impersonation.stop"),
          url: @stop_path,
          method: :delete,
          style: :secondary,
          size: :sm
        )
      )
    end
  end
end
