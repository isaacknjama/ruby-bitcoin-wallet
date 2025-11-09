class HealthController < ActionController::API
  def show
    bitcoin_status = check_bitcoin_core
    database_status = check_database

    status_code = (bitcoin_status && database_status) ? :ok : :service_unavailable

    render json: {
      status: status_code == :ok ? 'healthy' : 'unhealthy',
      timestamp: Time.current.iso8601,
      services: {
        bitcoin_core: {
          status: bitcoin_status ? 'connected' : 'unreachable',
          details: bitcoin_details
        },
        database: {
          status: database_status ? 'connected' : 'unreachable'
        }
      }
    }, status: status_code
  end

  private

  def check_bitcoin_core
    return false unless defined?(Bitcoin) && Bitcoin.rpc_client

    Bitcoin.rpc_client.getblockchaininfo
    true
  rescue
    false
  end

  def bitcoin_details
    return {} unless defined?(Bitcoin) && Bitcoin.rpc_client

    info = Bitcoin.rpc_client.getblockchaininfo
    {
      chain: info['chain'],
      blocks: info['blocks'],
      headers: info['headers']
    }
  rescue
    {}
  end

  def check_database
    ActiveRecord::Base.connection.execute('SELECT 1')
    true
  rescue
    false
  end
end
