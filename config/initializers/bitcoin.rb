# frozen_string_literal: true

# Bitcoin Core Integration Initializer
# This initializer loads the Bitcoin RPC client and performs initial setup

require_relative '../../lib/bitcoin/rpc_client'

Rails.application.configure do
  # Skip Bitcoin initialization during database tasks (migrations, schema load, etc.)
  next if defined?(Rails::Command::DbCommand) || ARGV.any? { |arg| arg.include?('db:') || arg.include?('generate') }

  # Load Bitcoin configuration
  config.bitcoin = config_for(:bitcoin).deep_symbolize_keys

  # Initialize Bitcoin RPC client as a singleton
  config.after_initialize do
    Rails.logger.info "Initializing Bitcoin Core integration for #{Rails.env} environment"

    begin
      # Create global Bitcoin RPC client instance
      Bitcoin.rpc_client = Bitcoin::RpcClient.new(Rails.configuration.bitcoin)

      # Perform health check
      health = Bitcoin.rpc_client.health_check

      if health[:status] == 'healthy'
        Rails.logger.info "Bitcoin Core connected: #{health[:chain]} network, #{health[:blocks]} blocks"
      else
        Rails.logger.warn "Bitcoin Core health check failed: #{health[:error]}"
      end
    rescue => e
      Rails.logger.error "Failed to initialize Bitcoin Core connection: #{e.message}"
      # Don't crash the application if Bitcoin node is unavailable
      # This allows development to continue even if node is temporarily down
    end
  end
end

# Create Bitcoin module namespace for global access
module Bitcoin
  class << self
    attr_accessor :rpc_client
  end
end
