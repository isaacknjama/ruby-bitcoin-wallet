class BlockchainSyncService
  def initialize(wallet)
    @wallet = wallet
    @rpc_client = Bitcoin.rpc_client
  end

  # Synchronize wallet with blockchain
  # Checks all addresses for new transactions and updates existing transaction confirmations
  def sync
    # 1. Check each address for new transactions
    check_addresses_for_transactions

    # 2. Update confirmations for pending transactions
    update_pending_transactions

    # 3. Maintain address pool (BIP44 gap limit)
    maintain_address_pool
  rescue => e
    Rails.logger.error "Blockchain sync failed for wallet #{@wallet.id}: #{e.message}"
    raise
  end

  private

  # Check all wallet addresses for new transactions
  def check_addresses_for_transactions
    @wallet.addresses.find_each do |address|
      check_address_for_transactions(address)
    end
  end

  # Check a specific address for transactions
  # @param address [Address] The address to check
  def check_address_for_transactions(address)
    # Use listunspent to find UTXOs for this address
    utxos = @rpc_client.listunspent(0, 9999999, [address.address])

    utxos.each do |utxo|
      # Create or update transaction record
      transaction = @wallet.transactions.find_or_initialize_by(
        txid: utxo['txid'],
        vout: utxo['vout']
      )

      # Skip if this transaction already exists and is confirmed
      next if transaction.persisted? && transaction.confirmed?

      # Update transaction details
      transaction.assign_attributes(
        address: address,
        amount: BigDecimal(utxo['amount'].to_s),
        confirmations: utxo['confirmations'],
        direction: 'incoming',
        status: utxo['confirmations'] >= 1 ? 'confirmed' : 'pending',
        spent: false
      )

      transaction.save!
    end

    # Update last checked timestamp
    address.update(last_checked_at: Time.current)
  rescue Bitcoin::RpcClient::RpcError => e
    Rails.logger.warn "Failed to check address #{address.address}: #{e.message}"
  end

  # Update confirmation counts for pending transactions
  def update_pending_transactions
    @wallet.transactions.where(status: 'pending').find_each do |tx|
      update_transaction_confirmations(tx)
    end
  end

  # Update confirmations for a specific transaction
  # @param transaction [Transaction] The transaction to update
  def update_transaction_confirmations(transaction)
    # Get transaction details from Bitcoin Core
    tx_info = @rpc_client.gettransaction(transaction.txid)

    confirmations = tx_info['confirmations'] || 0
    block_height = tx_info['blockheight']

    transaction.update!(
      confirmations: confirmations,
      status: confirmations >= 1 ? 'confirmed' : 'pending',
      block_height: block_height
    )
  rescue Bitcoin::RpcClient::RpcError => e
    # Transaction might not be in our wallet, try getrawtransaction
    begin
      raw_tx = @rpc_client.getrawtransaction(transaction.txid, true)
      confirmations = raw_tx['confirmations'] || 0

      transaction.update!(
        confirmations: confirmations,
        status: confirmations >= 1 ? 'confirmed' : 'pending',
        block_height: raw_tx['blockheight']
      )
    rescue
      Rails.logger.warn "Could not update transaction #{transaction.txid}: #{e.message}"
    end
  end

  # Maintain address pool according to BIP44 gap limit
  # Generate new addresses if we're running low on unused addresses
  def maintain_address_pool
    # Count unused addresses (addresses with no transactions)
    unused_count = @wallet.addresses
      .where.not(id: Transaction.select(:address_id).distinct)
      .count

    gap_limit = 20 # BIP44 standard

    if unused_count < gap_limit
      addresses_needed = gap_limit - unused_count
      AddressService.new(@wallet).generate_addresses(addresses_needed)

      Rails.logger.info "Generated #{addresses_needed} new addresses for wallet #{@wallet.id}"
    end
  end
end
