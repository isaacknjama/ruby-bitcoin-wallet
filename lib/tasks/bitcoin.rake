# frozen_string_literal: true

namespace :bitcoin do
  desc 'Check Bitcoin Core node health and connectivity'
  task health: :environment do
    puts "\n" + "=" * 60
    puts "Bitcoin Core Node Health Check"
    puts "=" * 60

    begin
      health = Bitcoin.rpc_client.health_check

      if health[:status] == 'healthy'
        puts "\nStatus: #{health[:status].upcase}".colorize(:green)
        puts "\nNode Information:"
        puts "  Network: #{health[:chain]}"
        puts "  Blocks: #{health[:blocks]}"
        puts "  Headers: #{health[:headers]}"
        puts "  Synced: #{health[:synced] ? 'Yes' : 'No'}"
        puts "  Connections: #{health[:connections]}"
        puts "  Version: #{health[:version]}"

        if health[:warnings].present?
          puts "\nWarnings:"
          Array(health[:warnings]).each do |warning|
            puts "  - #{warning}".colorize(:yellow)
          end
        end

        # Get wallet info
        wallet_info = Bitcoin.rpc_client.getwalletinfo
        puts "\nWallet Information:"
        puts "  Name: #{wallet_info['walletname']}"
        puts "  Balance: #{wallet_info['balance']} BTC"
        puts "  Unconfirmed Balance: #{wallet_info['unconfirmed_balance']} BTC"
        puts "  Transactions: #{wallet_info['txcount']}"

        puts "\n" + "=" * 60
        puts "All systems operational!".colorize(:green)
        puts "=" * 60 + "\n"
      else
        puts "\nStatus: #{health[:status].upcase}".colorize(:red)
        puts "Error: #{health[:error]}"
        puts "Error Class: #{health[:error_class]}"
        exit 1
      end
    rescue => e
      puts "\nStatus: FAILED".colorize(:red)
      puts "Error: #{e.message}"
      puts "Backtrace:"
      puts e.backtrace.first(5).join("\n")
      exit 1
    end
  end

  desc 'Display Bitcoin node configuration'
  task config: :environment do
    puts "\n" + "=" * 60
    puts "Bitcoin Configuration (#{Rails.env})"
    puts "=" * 60

    config = Rails.configuration.bitcoin

    puts "\nRPC Connection:"
    puts "  Host: #{config[:rpc][:host]}"
    puts "  Port: #{config[:rpc][:port]}"
    puts "  Username: #{config[:rpc][:username]}"
    puts "  Password: #{'*' * config[:rpc][:password].length}"
    puts "  Timeout: #{config[:rpc][:timeout]}s"

    puts "\nNetwork:"
    puts "  Type: #{config[:network]}"

    puts "\nWallet:"
    puts "  Name: #{config[:wallet][:name]}"
    puts "  Descriptors: #{config[:wallet][:descriptors]}"

    puts "\nZeroMQ:"
    puts "  Block: #{config[:zmq][:block]}"
    puts "  Transaction: #{config[:zmq][:tx]}"

    puts "\n" + "=" * 60 + "\n"
  end

  desc 'Generate blocks in regtest (development only)'
  task :generate, [:count] => :environment do |t, args|
    unless Rails.configuration.bitcoin[:network] == 'regtest'
      puts "Error: Block generation only available in regtest mode".colorize(:red)
      exit 1
    end

    count = (args[:count] || 1).to_i
    puts "\nGenerating #{count} block(s)..."

    begin
      address = Bitcoin.rpc_client.getnewaddress
      result = Bitcoin.rpc_client.generatetoaddress(count, address)

      puts "Successfully generated #{count} block(s)".colorize(:green)
      puts "\nBlock hashes:"
      result.each_with_index do |hash, i|
        puts "  Block #{i + 1}: #{hash}"
      end

      # Show updated blockchain info
      info = Bitcoin.rpc_client.getblockchaininfo
      puts "\nCurrent blockchain height: #{info['blocks']}"
    rescue => e
      puts "Failed to generate blocks: #{e.message}".colorize(:red)
      exit 1
    end
  end

  desc 'Get wallet balance'
  task balance: :environment do
    begin
      balance = Bitcoin.rpc_client.getbalance
      wallet_info = Bitcoin.rpc_client.getwalletinfo

      puts "\n" + "=" * 60
      puts "Wallet Balance"
      puts "=" * 60
      puts "\nConfirmed: #{balance} BTC"
      puts "Unconfirmed: #{wallet_info['unconfirmed_balance']} BTC"
      puts "Total: #{balance + wallet_info['unconfirmed_balance']} BTC"
      puts "\n" + "=" * 60 + "\n"
    rescue => e
      puts "Failed to get balance: #{e.message}".colorize(:red)
      exit 1
    end
  end

  desc 'List recent transactions'
  task :transactions, [:count] => :environment do |t, args|
    count = (args[:count] || 10).to_i

    begin
      transactions = Bitcoin.rpc_client.listtransactions(count)

      puts "\n" + "=" * 60
      puts "Recent Transactions (#{transactions.count})"
      puts "=" * 60

      if transactions.empty?
        puts "\nNo transactions found."
      else
        transactions.reverse.each do |tx|
          puts "\nTxID: #{tx['txid']}"
          puts "  Category: #{tx['category']}"
          puts "  Amount: #{tx['amount']} BTC"
          puts "  Confirmations: #{tx['confirmations']}"
          puts "  Time: #{Time.at(tx['time']).strftime('%Y-%m-%d %H:%M:%S')}"
          puts "  Address: #{tx['address']}" if tx['address']
        end
      end

      puts "\n" + "=" * 60 + "\n"
    rescue => e
      puts "Failed to list transactions: #{e.message}".colorize(:red)
      exit 1
    end
  end

  desc 'Get new receiving address'
  task :newaddress, [:label] => :environment do |t, args|
    label = args[:label] || ''

    begin
      address = Bitcoin.rpc_client.getnewaddress(label)

      puts "\n" + "=" * 60
      puts "New Receiving Address"
      puts "=" * 60
      puts "\n#{address}"
      puts "\nLabel: #{label}" unless label.empty?
      puts "\n" + "=" * 60 + "\n"
    rescue => e
      puts "Failed to generate address: #{e.message}".colorize(:red)
      exit 1
    end
  end

  desc 'Quick setup for development (create wallet and generate blocks)'
  task setup: :environment do
    unless Rails.configuration.bitcoin[:network] == 'regtest'
      puts "Error: Setup task only available in regtest mode".colorize(:red)
      exit 1
    end

    puts "\n" + "=" * 60
    puts "Bitcoin Development Setup"
    puts "=" * 60

    begin
      # Health check
      puts "\n1. Checking Bitcoin node connection..."
      health = Bitcoin.rpc_client.health_check
      if health[:status] == 'healthy'
        puts "   Connected to #{health[:chain]} network".colorize(:green)
      else
        raise "Node not healthy: #{health[:error]}"
      end

      # Generate initial blocks for mining rewards
      puts "\n2. Generating initial blocks (101 blocks for mature coinbase)..."
      address = Bitcoin.rpc_client.getnewaddress('mining')
      Bitcoin.rpc_client.generatetoaddress(101, address)
      puts "   Blocks generated successfully".colorize(:green)

      # Show balance
      balance = Bitcoin.rpc_client.getbalance
      puts "\n3. Wallet balance: #{balance} BTC".colorize(:green)

      puts "\n" + "=" * 60
      puts "Setup complete! Your development wallet is ready.".colorize(:green)
      puts "=" * 60 + "\n"
    rescue => e
      puts "\nSetup failed: #{e.message}".colorize(:red)
      exit 1
    end
  end
end

# Helper to colorize output
class String
  def colorize(color_code)
    case color_code
    when :red
      "\e[31m#{self}\e[0m"
    when :green
      "\e[32m#{self}\e[0m"
    when :yellow
      "\e[33m#{self}\e[0m"
    else
      self
    end
  end
end
