# frozen_string_literal: true

require "recording_studio_admin"

module RecordingStudioUser
  module Admin
    # One date-range filter for every admin screen. A missing or blank range
    # is Last 4 weeks (28 days ending today). FlatPack's date range picker
    # already offers that preset, so the field shows it as selected. An
    # explicit preset or start and end still wins.
    module DateRangeFilter
      DEFAULT_PRESET = :last_4_weeks

      def date_range_filter(field:)
        filter :date_range, field: field, default: DEFAULT_PRESET
      end
    end

    class UsersSection < RecordingStudioAdmin::Section
      key "users"
      icon :user_group
      title "Users"
      subtitle "Review sitewide user accounts"
      blast_radius :site

      link :users,
           text: "Users admin",
           url: ->(context) { context.admin_screen_path("recording_studio_users") },
           style: :secondary
      widget "widgets.users.total", view_variant: :compact
    end

    class UsersScreen < RecordingStudioAdmin::Screen
      extend DateRangeFilter

      key "recording_studio_users"
      icon :user_group
      title "Users"
      subtitle "Review sitewide user accounts"
      blast_radius :site
      query { |_context| RecordingStudioUser.config.user_class.order(created_at: :desc) }
      filter_presentation :inline
      date_range_filter field: :created_at
      filter :group_by, values: %i[day week month], default: :day
      filter :search,
             display_label: "Search",
             apply: ->(relation, term, _context) { RecordingStudioUser::AdminUserLookup.search_users(relation, term) }

      chart do
        title "Users over time"
        type :line
        series { |context| [{ name: "Users", data: RecordingStudioUser::Admin.user_creation_series(context.query_result.relation) }] }
      end

      table do
        column :display_name,
               title: "Name",
               sortable: false,
               value: ->(user, _context) { RecordingStudioUser.display_name_for(user) }
        column :email, title: "Email"
        column :created_at, title: "Created at"
        action :impersonate,
               text: -> { I18n.t("recording_studio_user.admin.impersonation.action") },
               url: ->(user, context) { RecordingStudioUser::AdminUserLookup.impersonation_start_path(user, context) },
               method: :post,
               confirm: -> { I18n.t("recording_studio_user.admin.impersonation.confirm") },
               blast_radius: :site,
               visible_if: ->(user, context) { RecordingStudioUser::AdminUserLookup.impersonation_visible?(user, context) }
      end
      widget "widgets.users.total"

      button :invite_user,
             text: "Invite user",
             style: :primary,
             url: ->(context) { RecordingStudioUser::Admin.invite_path(context) },
             visible_if: ->(context) { RecordingStudioUser::Admin.invite_button_visible?(context) }
    end

    class InvitesResource < RecordingStudioAdmin::Resource
      key "recording_studio_user_invites"
      title "User invites"
      section "users"
      blast_radius :site

      action :create,
             text: "Invite user",
             url: -> { RecordingStudioUser::Admin.invite_create_path },
             method: :post,
             required_role: :admin,
             blast_radius: :site
    end

    TotalUsersWidget = RecordingStudioAdmin::Widget.new("widgets.users.total", blast_radius: :site) do
      type :number
      title "Total users"
      value { |_context| RecordingStudioUser.config.user_class.count }
      link_to { |context| RecordingStudioUser.mounted_admin_path(context) }
      hide_change
      hide_period
    end

    class << self
      def register!
        RecordingStudioAdmin.register_section(UsersSection)
        RecordingStudioAdmin.register_screen(UsersScreen)
        RecordingStudioAdmin.register_widget(TotalUsersWidget)
        RecordingStudioAdmin.register_resource(InvitesResource)
      end

      def invite_path(context = nil)
        engine_route(context, :new_admin_invite_path) ||
          "#{RecordingStudioUser.config.mount_path}/#{RecordingStudioUser.config.admin_route_path}/invites/new"
      end

      def invite_create_path
        "#{RecordingStudioUser.config.mount_path}/#{RecordingStudioUser.config.admin_route_path}/invites"
      end

      def invite_button_visible?(context)
        RecordingStudioAdmin::BlastRadius.authorize!(UsersScreen, context: context)
        RecordingStudioAccessible.admin?(actor: context.current_actor, role: :admin, context: context)
      rescue RecordingStudioAdmin::AuthorizationFailed
        false
      end

      def user_creation_series(users)
        users.reorder(nil)
             .group("DATE(created_at)")
             .order(Arel.sql("DATE(created_at)"))
             .count
             .map { |date, count| { x: date.to_s, y: count } }
      end

      def engine_route(context, name)
        return unless context.respond_to?(:controller)

        controller = context.controller
        return unless controller.respond_to?(:main_app)

        routes = controller.main_app
        proxy = routes.recording_studio_users if routes.respond_to?(:recording_studio_users)
        proxy.public_send(name) if proxy.respond_to?(name)
      end
      private :engine_route
    end
  end
end
