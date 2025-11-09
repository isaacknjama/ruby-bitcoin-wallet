class TransactionService
  def initialize(wallet)
    @wallet = wallet
    @rpc_client = Bitcoin.rpc_client
    @key_manager = KeyManager.new(determine_network)
  end

  # Send Bitcoin to an address
  # @param to_address [String] Recipient Bitcoin address
  # @param amount [BigDecimal] Amount in BTC
  # @param fee_rate [Float] Fee rate in sat/vB (optional, will estimate if not provided)
  # @return [Transaction] Created transaction record
  def send_bitcoin(to_address:, amount:, fee_rate: nil)
    # 1. Validate recipient address
    validate_address!(to_address)

    # 2. Convert BTC to satoshis
    amount_satoshis = (amount * 100_000_000).to_i

    # 3. Select UTXOs to spend
    utxos = select_utxos(amount_satoshis)
    raise InsufficientFundsError, 'Insufficient funds' if utxos.empty?

    input_total = utxos.sum { |utxo| (utxo.amount * 100_000_000).to_i }
    raise InsufficientFundsError, 'Insufficient funds' if input_total < amount_satoshis

    # 4. Estimate or use provided fee
    fee_satoshis = fee_rate ? calculate_fee(utxos.size, 2, fee_rate) : estimate_fee(utxos.size, 2)

    # 5. Check if we have enough for amount + fee
    if input_total < (amount_satoshis + fee_satoshis)
      raise InsufficientFundsError, "Insufficient funds. Need #{amount_satoshis + fee_satoshis} sat, have #{input_total} sat"
    end

    # 6. Build transaction
    tx_hex = build_transaction(utxos, to_address, amount_satoshis, fee_satoshis, input_total)

    # 7. Broadcast transaction
    txid = @rpc_client.sendrawtransaction(tx_hex)

    # 8. Mark input UTXOs as spent
    utxos.each { |utxo| utxo.update!(spent: true) }

    # 9. Record outgoing transaction
    record_outgoing_transaction(txid, to_address, amount, fee_satoshis)
  rescue Bitcoin::RpcClient::RpcError => e
    raise TransactionBroadcastError, "Failed to broadcast transaction: #{e.message}"
  end

  # Get transaction history for wallet
  # @param direction [String] Filter by 'incoming', 'outgoing', or nil for all
  # @param limit [Integer] Maximum number of transactions to return
  # @return [ActiveRecord::Relation<Transaction>]
  def transaction_history(direction: nil, limit: 50)
    query = @wallet.transactions.recent

    query = query.where(direction: direction) if direction

    query.limit(limit)
  end

  # Get transaction details
  # @param txid [String] Transaction ID
  # @return [Transaction, nil]
  def find_transaction(txid)
    @wallet.transactions.find_by(txid: txid)
  end

  private

  # Validate Bitcoin address
  def validate_address!(address)
    result = @rpc_client.validateaddress(address)
    raise InvalidAddressError, 'Invalid Bitcoin address' unless result['isvalid']
  rescue Bitcoin::RpcClient::RpcError => e
    raise InvalidAddressError, "Address validation failed: #{e.message}"
  end

  # Select UTXOs for spending using greedy algorithm
  # @param target_amount [Integer] Target amount in satoshis
  # @return [Array<Transaction>] Selected UTXOs
  def select_utxos(target_amount)
    available_utxos = @wallet.transactions
      .incoming
      .where('confirmations >= 1')
      .where(spent: false)
      .order(amount: :desc)

    selected = []
    total = 0

    available_utxos.each do |utxo|
      selected << utxo
      total += (utxo.amount * 100_000_000).to_i
      break if total >= target_amount
    end

    selected
  end

  # Calculate transaction fee
  # @param inputs [Integer] Number of inputs
  # @param outputs [Integer] Number of outputs
  # @param fee_rate [Float] Fee rate in sat/vB
  # @return [Integer] Fee in satoshis
  def calculate_fee(inputs, outputs, fee_rate)
    # Rough estimate: each input ~148 bytes, each output ~34 bytes, overhead ~10 bytes
    tx_size = (inputs * 148) + (outputs * 34) + 10
    (tx_size * fee_rate).ceil
  end

  # Estimate fee using Bitcoin Core
  # @param inputs [Integer] Number of inputs
  # @param outputs [Integer] Number of outputs
  # @return [Integer] Fee in satoshis
  def estimate_fee(inputs, outputs)
    begin
      result = @rpc_client.estimatesmartfee(6) # 6 blocks target
      fee_rate_btc_per_kb = result['feerate'] || 0.00001 # Fallback to 1 sat/vB
      fee_rate_sat_per_byte = (fee_rate_btc_per_kb * 100_000_000 / 1000).ceil
    rescue
      fee_rate_sat_per_byte = 1 # Fallback for regtest
    end

    calculate_fee(inputs, outputs, fee_rate_sat_per_byte)
  end

  # Build and sign transaction
  # @param utxos [Array<Transaction>] UTXOs to spend
  # @param to_address [String] Recipient address
  # @param amount_satoshis [Integer] Amount to send in satoshis
  # @param fee_satoshis [Integer] Fee in satoshis
  # @param input_total [Integer] Total input value in satoshis
  # @return [String] Signed transaction hex
  def build_transaction(utxos, to_address, amount_satoshis, fee_satoshis, input_total)
    # Create raw transaction using Bitcoin Core
    inputs = utxos.map do |utxo|
      { txid: utxo.txid, vout: utxo.vout }
    end

    # Calculate change
    change_amount_satoshis = input_total - amount_satoshis - fee_satoshis

    # Build outputs
    outputs = { to_address => (amount_satoshis / 100_000_000.0) }

    # Add change output if significant (above dust threshold)
    if change_amount_satoshis > 546 # Dust threshold
      change_address = AddressService.new(@wallet).generate_change_address
      outputs[change_address.address] = (change_amount_satoshis / 100_000_000.0)
    end

    # Create raw transaction
    raw_tx = @rpc_client.createrawtransaction(inputs, outputs)

    # Sign the transaction using wallet's private key
    signed_tx = sign_transaction(raw_tx, utxos)

    signed_tx
  end

  # Sign transaction
  # @param raw_tx_hex [String] Raw transaction hex
  # @param utxos [Array<Transaction>] UTXOs being spent
  # @return [String] Signed transaction hex
  def sign_transaction(raw_tx_hex, utxos)
    # Decrypt wallet seed
    seed_hex = @wallet.seed

    # Generate master key
    master_key = @key_manager.seed_to_master_key(seed_hex)

    # For simplicity in regtest, we'll use Bitcoin Core's signrawtransactionwithwallet
    # In production, you'd want to sign client-side for better security
    result = @rpc_client.signrawtransactionwithwallet(raw_tx_hex)

    unless result['complete']
      raise TransactionSigningError, 'Failed to sign transaction'
    end

    result['hex']
  ensure
    # Clear sensitive data
    seed_hex = nil
    master_key = nil
  end

  # Record outgoing transaction
  def record_outgoing_transaction(txid, to_address, amount, fee_satoshis)
    # We'll create a transaction record for the outgoing payment
    # Note: We don't have a specific "from" address since UTXOs can come from multiple addresses
    # We'll use the first address in the wallet for simplicity
    address = @wallet.addresses.first

    @wallet.transactions.create!(
      txid: txid,
      address: address,
      direction: 'outgoing',
      amount: amount,
      confirmations: 0,
      status: 'pending',
      vout: nil # Outgoing transactions don't track vout
    )
  end

  # Determine network
  def determine_network
    :regtest
  end

  # Custom errors
  class InsufficientFundsError < StandardError; end
  class InvalidAddressError < StandardError; end
  class TransactionBroadcastError < StandardError; end
  class TransactionSigningError < StandardError; end
end
