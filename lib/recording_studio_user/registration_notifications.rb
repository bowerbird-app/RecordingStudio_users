# frozen_string_literal: true

module RecordingStudioUser
  module RegistrationNotifications
    TYPE = :new_user_registration
    SCREEN_KEY = "recording_studio_users"
    COPY_PREFIX = "recording_studio_user.notifications.new_user_registration"
    TYPE_OPTIONS = {
      label_key: "#{COPY_PREFIX}.label",
      description_key: "#{COPY_PREFIX}.description",
      title_key: "#{COPY_PREFIX}.title",
      body_key: "#{COPY_PREFIX}.body",
      trigger_key: "#{COPY_PREFIX}.trigger",
      audience: :admin,
      scope: :optional_root,
      category: :system,
      allowed_cadences: %i[individual daily every_other_day weekly biweekly monthly],
      default_cadence: :individual,
      required_cadence: nil,
      params: [:user],
      sample_params: { user: "Alex Rivera" }
    }.freeze

    module_function

    def register!
      return unless notifications_ready?

      RecordingStudioNotifications.register_notification_type(TYPE, **type_options)
    end

    def notify!(user_id:)
      return unless notifications_ready?

      user = resolve_user(user_id)
      return if user.nil?

      RecordingStudioNotifications.notify_admin(**notify_attributes(user))
    rescue StandardError => e
      report_failure(e)
    end

    def notifications_ready?
      defined?(RecordingStudioNotifications) &&
        RecordingStudioNotifications.respond_to?(:notify_admin) &&
        RecordingStudioNotifications.respond_to?(:register_notification_type)
    end

    def type_options
      TYPE_OPTIONS.merge(available_channels: available_channels)
    end

    def available_channels
      (RecordingStudioNotifications.channels.keys | %i[in_app email push])
    end

    def resolve_user(user_id)
      return if user_id.blank?

      RecordingStudioUser.config.user_class.find_by(id: user_id)
    rescue ArgumentError, NameError
      nil
    end

    def notify_attributes(user)
      attributes = {
        notification_type: TYPE,
        idempotency_key: "new-user-registration/#{user.id}",
        params: { user: user_label(user) },
        actor: user
      }
      url = users_screen_path
      attributes[:url] = url if url.present?
      attributes
    end

    def user_label(user)
      name = RecordingStudioUser.display_name_for(user).to_s.strip
      return name if name.present?

      user.email.to_s
    end

    def users_screen_path
      return unless defined?(RecordingStudioAdmin) && RecordingStudioAdmin.respond_to?(:screen_path)

      RecordingStudioAdmin.screen_path(SCREEN_KEY)
    end

    def report_failure(error)
      if defined?(Rails) && Rails.respond_to?(:logger) && Rails.logger
        Rails.logger.error(
          "[RecordingStudioUser] new user registration notification failed: " \
          "#{error.class}: #{error.message}"
        )
      end
      return unless defined?(Rails) && Rails.respond_to?(:error) && Rails.error

      Rails.error.report(error, handled: true)
    end
    private_class_method :resolve_user, :notify_attributes, :user_label, :users_screen_path,
                         :report_failure, :type_options, :available_channels
  end
end
