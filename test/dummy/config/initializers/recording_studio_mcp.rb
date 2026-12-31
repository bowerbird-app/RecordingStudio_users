# frozen_string_literal: true

# Dummy-only. Production Users does not depend on MCP. Tools are opt-in since
# MCP 0.40, so the dummy operations server includes the Users endpoint and
# metric tools that the dummy MCP tests call.
RecordingStudioMcp.configure do |config|
  config.events_enabled = false
end

Rails.application.config.to_prepare do
  RecordingStudioUser::McpCopy.register!

  servers = RecordingStudioMcp.configuration.servers
  return if servers.key?("operations") || servers.key?(:operations)

  RecordingStudioMcp.register_server(:operations, api: :operations, allow_sensitive: true) do
    include_tools(
      *RecordingStudioUser::McpCopy::ENDPOINT_NAMES,
      *RecordingStudioUser::McpCopy.tool_names(api: :operations)
    )
  end
end
