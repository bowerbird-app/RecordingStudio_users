# frozen_string_literal: true

require_relative "mcp_copy/copy"

module RecordingStudioUser
  # Registers Users named MCP tools when Recording Studio MCP is loaded.
  # This gem does not depend on it. Hosts that skip MCP keep the UI and API only.
  # Catalog metrics are not register_tool targets. Hosts include them by name.
  module McpCopy
    OPERATIONS_METRIC_NAMES = %w[
      users-total
      users-signups
      users-total_over_time
      users-by_method
      users-confirmation
      otp_challenges-failed_over_time
    ].freeze
    ENDPOINT_NAMES = %w[users users_create users_show users_update profile_show profile_update].freeze
    ENDPOINTS = {
      "users" => :users,
      "users_create" => :users_create,
      "users_show" => :users_show,
      "users_update" => :users_update,
      "profile_show" => :profile_show,
      "profile_update" => :profile_update
    }.freeze

    module_function

    def mcp_available?
      defined?(::RecordingStudioMcp) && ::RecordingStudioMcp.respond_to?(:register_tool)
    end

    def mcp
      ::RecordingStudioMcp
    end

    def register!
      return unless mcp_available?

      register_tools(ENDPOINT_NAMES)
    end

    def tool_names(api: nil)
      case api&.to_sym
      when :public then []
      else
        if Metrics.confirmable_column?(RecordingStudioUser.config.user_class)
          OPERATIONS_METRIC_NAMES
        else
          OPERATIONS_METRIC_NAMES - %w[users-confirmation]
        end
      end
    end

    def register_tools(names)
      names.each { |name| register_named_tool(name) }
    end

    def register_named_tool(name)
      mcp.register_tool(**tool_registration(name))
    end

    def tool_registration(name)
      {
        name: name,
        endpoint: ENDPOINTS.fetch(name),
        title: Copy::TITLES.fetch(name),
        description: Copy::DESCRIPTIONS.fetch(name),
        input: tool_input(name),
        output: Copy::OUTPUTS.fetch(name)
      }
    end

    def tool_input(name)
      input = Copy::INPUTS.fetch(name)
      return input unless name == "profile_update" && RecordingStudioUser.config.profile_phone_enabled?

      input.merge(
        "phone_country" => { description: "ISO alpha-2 country code, such as AU." },
        "phone_number" => { description: "National number or E.164. Blank clears the number." },
        "show_phone_number" => { description: "When true, the number is on the public profile." }
      )
    end
  end
end
