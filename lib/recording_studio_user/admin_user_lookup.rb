# frozen_string_literal: true

module RecordingStudioUser
  # Users-screen search and the Impersonate row. Kept off Admin so that module
  # stays within its length limit.
  module AdminUserLookup
    module_function

    def impersonation_start_path(user, context = nil)
      routed = engine_route(context, :admin_impersonation_path, user.id)
      routed || fallback_impersonation_path(user)
    end

    def impersonation_visible?(user, context)
      return false unless RecordingStudioUser.config.impersonation_enabled?

      actor = true_actor(context)
      return false if actor.blank? || user == actor
      return false if impersonating_from?(context)

      RecordingStudioAdmin::BlastRadius.allowed?(Admin::UsersScreen, context: actor_context(context, actor))
    end

    def search_users(relation, term)
      query = term.to_s.strip
      return relation if query.blank?

      relation.where(search_match_sql(relation), pattern: search_pattern(relation, query))
    end

    def fallback_impersonation_path(user)
      prefix = "#{RecordingStudioUser.config.mount_path}/#{RecordingStudioUser.config.admin_route_path}"
      "#{prefix}/impersonations/#{user.id}"
    end

    def engine_route(context, name, *)
      return unless context.respond_to?(:controller)

      controller = context.controller
      return unless controller.respond_to?(:main_app)

      proxy = controller.main_app.recording_studio_users if controller.main_app.respond_to?(:recording_studio_users)
      proxy.public_send(name, *) if proxy.respond_to?(name)
    end

    def true_actor(context)
      controller = context.controller if context.respond_to?(:controller)
      return controller.true_user if controller.respond_to?(:true_user)

      context.current_actor if context.respond_to?(:current_actor)
    end

    def impersonating_from?(context)
      controller = context.controller if context.respond_to?(:controller)
      controller.respond_to?(:impersonating_user?) && controller.impersonating_user?
    end

    def actor_context(context, actor)
      return context if context.respond_to?(:current_actor) && context.current_actor == actor

      RecordingStudioAdmin::Context.new(
        params: context.respond_to?(:params) ? context.params : {},
        current_actor: actor,
        controller: context.respond_to?(:controller) ? context.controller : nil,
        routes: context.respond_to?(:routes) ? context.routes : nil,
        view_context: context.respond_to?(:view_context) ? context.view_context : nil
      )
    end

    def search_pattern(relation, query)
      "%#{relation.sanitize_sql_like(query.downcase)}%"
    end

    def search_match_sql(relation)
      users = quote_search_table(relation, relation.klass.table_name)
      profiles = quote_search_table(relation, Profile.table_name)
      "#{email_match_sql(users)} OR EXISTS (#{profile_match_sql(profiles, users)})"
    end

    def email_match_sql(users)
      "LOWER(#{users}.email) LIKE :pattern"
    end

    def profile_match_sql(profiles, users)
      names = profile_name_match_sql
      "SELECT 1 FROM #{profiles} searched_profiles WHERE searched_profiles.user_id = #{users}.id AND (#{names})"
    end

    def profile_name_match_sql
      "LOWER(searched_profiles.first_name) LIKE :pattern OR " \
        "LOWER(COALESCE(searched_profiles.last_name, '')) LIKE :pattern OR " \
        "LOWER(CONCAT(searched_profiles.first_name, ' ', COALESCE(searched_profiles.last_name, ''))) LIKE :pattern"
    end

    def quote_search_table(relation, name)
      relation.klass.connection.quote_table_name(name)
    end
  end
end
