# frozen_string_literal: true

require 'net/http'
require 'json'

module Bitcoin
  # Bitcoin Core RPC Client
  # Provides a Ruby interface to communicate with Bitcoin Core via JSON-RPC
  #
  # Usage:
  #   client = Bitcoin::RpcClient.new
  #   info = client.getblockchaininfo
  #   balance = client.getbalance
  #
  class RpcClient
    class RpcError < StandardError; end
    class ConnectionError < RpcError; end
    class AuthenticationError < RpcError; end
    class TimeoutError < RpcError; end

    attr_reader :config

    def initialize(config = nil)
      @config = config || load_config
      @request_counter = 0
    end

    # Core RPC Methods

    # Get blockchain information
    def getblockchaininfo
      call('getblockchaininfo')
    end

    # Get network information
    def getnetworkinfo
      call('getnetworkinfo')
    end

    # Get wallet balance
    # @param confirmations [Integer] minimum confirmations (default: from config)
    def getbalance(confirmations = nil)
      confirmations ||= @config.dig(:transaction, :min_confirmations) || 1
      call('getbalance', '*', confirmations)
    end

    # Get new receiving address
    # @param label [String] optional label for the address
    # @param address_type [String] address type: 'legacy', 'p2sh-segwit', 'bech32'
    def getnewaddress(label = '', address_type = 'bech32')
      call('getnewaddress', label, address_type)
    end

    # List transactions
    # @param count [Integer] number of transactions to return
    # @param skip [Integer] number of transactions to skip
    def listtransactions(count = 10, skip = 0)
      call('listtransactions', '*', count, skip)
    end

    # Send to address
    # @param address [String] destination Bitcoin address
    # @param amount [Float] amount to send in BTC
    # @param comment [String] optional comment
    def sendtoaddress(address, amount, comment = '')
      call('sendtoaddress', address, amount, comment)
    end

    # Generate blocks (regtest only)
    # @param nblocks [Integer] number of blocks to generate
    # @param address [String] optional address to receive coinbase
    def generatetoaddress(nblocks, address = nil)
      address ||= getnewaddress
      call('generatetoaddress', nblocks, address)
    end

    # Get transaction details
    # @param txid [String] transaction ID
    def gettransaction(txid)
      call('gettransaction', txid)
    end

    # Estimate smart fee
    # @param conf_target [Integer] confirmation target in blocks
    def estimatesmartfee(conf_target = 6)
      call('estimatesmartfee', conf_target)
    end

    # List unspent transaction outputs
    # @param minconf [Integer] minimum confirmations
    # @param maxconf [Integer] maximum confirmations
    def listunspent(minconf = 1, maxconf = 9999999)
      call('listunspent', minconf, maxconf)
    end

    # Wallet Management

    # Load wallet
    # @param wallet_name [String] name of wallet to load
    def loadwallet(wallet_name)
      call('loadwallet', wallet_name)
    end

    # Create wallet
    # @param wallet_name [String] name of wallet to create
    # @param descriptors [Boolean] create descriptor wallet
    def createwallet(wallet_name, descriptors = true)
      call('createwallet', wallet_name, false, false, '', false, descriptors)
    end

    # List loaded wallets
    def listwallets
      call('listwallets')
    end

    # Get wallet info
    def getwalletinfo
      call('getwalletinfo')
    end

    # Health Check

    # Check if Bitcoin node is accessible and synced
    # @return [Hash] health status with details
    def health_check
      blockchain_info = getblockchaininfo
      network_info = getnetworkinfo

      {
        status: 'healthy',
        chain: blockchain_info['chain'],
        blocks: blockchain_info['blocks'],
        headers: blockchain_info['headers'],
        synced: !blockchain_info['initialblockdownload'],
        connections: network_info['connections'],
        version: network_info['version'],
        warnings: blockchain_info['warnings']
      }
    rescue => e
      {
        status: 'unhealthy',
        error: e.message,
        error_class: e.class.name
      }
    end

    private

    # Make RPC call to Bitcoin Core
    # @param method [String] RPC method name
    # @param params [Array] method parameters
    def call(method, *params)
      @request_counter += 1

      request_body = {
        jsonrpc: '1.0',
        id: "ruby-#{@request_counter}",
        method: method,
        params: params
      }.to_json

      response = make_http_request(request_body)
      result = JSON.parse(response.body)

      if result['error']
        raise RpcError, "Bitcoin RPC Error: #{result['error']['message']}"
      end

      result['result']
    rescue Net::OpenTimeout, Net::ReadTimeout => e
      raise TimeoutError, "Bitcoin RPC timeout: #{e.message}"
    rescue SocketError, Errno::ECONNREFUSED => e
      raise ConnectionError, "Cannot connect to Bitcoin node: #{e.message}"
    rescue JSON::ParserError => e
      raise RpcError, "Invalid JSON response: #{e.message}"
    end

    # Make HTTP request to Bitcoin Core RPC
    def make_http_request(request_body)
      uri = URI("http://#{@config[:rpc][:host]}:#{@config[:rpc][:port]}/")
      http = Net::HTTP.new(uri.host, uri.port)
      http.read_timeout = @config[:rpc][:timeout]

      request = Net::HTTP::Post.new(uri.path)
      request.basic_auth(@config[:rpc][:username], @config[:rpc][:password])
      request.content_type = 'text/plain'
      request.body = request_body

      response = http.request(request)

      case response.code.to_i
      when 401
        raise AuthenticationError, 'Bitcoin RPC authentication failed'
      when 500
        # Bitcoin Core returns 500 for RPC errors, but body contains error details
        response
      when 200
        response
      else
        raise RpcError, "Unexpected HTTP status: #{response.code}"
      end
    end

    # Load configuration from config/bitcoin.yml
    def load_config
      config_file = Rails.root.join('config', 'bitcoin.yml')
      yaml_config = YAML.load_file(config_file, aliases: true)
      env_config = yaml_config[Rails.env] || yaml_config['development']

      # Process ERB in config values
      deep_symbolize_keys(env_config)
    end

    # Convert all keys to symbols recursively
    def deep_symbolize_keys(hash)
      hash.each_with_object({}) do |(key, value), result|
        new_key = key.to_sym
        new_value = value.is_a?(Hash) ? deep_symbolize_keys(value) : value
        result[new_key] = new_value
      end
    end
  end
end
