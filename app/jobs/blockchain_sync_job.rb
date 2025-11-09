class BlockchainSyncJob < ApplicationJob
  queue_as :default

  # Synchronize all wallets with the blockchain
  # This job should be run periodically (e.g., every 30 seconds)
  def perform
    Rails.logger.info "Starting blockchain sync for all wallets"

    wallet_count = 0
    transaction_count = 0

    Wallet.find_each do |wallet|
      begin
        initial_tx_count = wallet.transactions.count

        BlockchainSyncService.new(wallet).sync

        new_tx_count = wallet.transactions.count
        new_transactions = new_tx_count - initial_tx_count

        wallet_count += 1
        transaction_count += new_transactions

        Rails.logger.debug "Synced wallet #{wallet.id}: #{new_transactions} new transactions"
      rescue => e
        Rails.logger.error "Failed to sync wallet #{wallet.id}: #{e.message}"
        # Continue with other wallets even if one fails
      end
    end

    Rails.logger.info "Blockchain sync completed: #{wallet_count} wallets, #{transaction_count} new transactions"
  end
end
