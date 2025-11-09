class WalletService
  def initialize(network: :regtest)
    @key_manager = KeyManager.new(network)
    @network = network
  end

  # Create a new wallet with BIP39 mnemonic
  # @param name [String] Wallet name
  # @param words [Integer] Number of mnemonic words (12 or 24)
  # @return [Hash] { wallet: Wallet, mnemonic: String }
  def create_wallet(name:, words: 12)
    # Generate BIP39 mnemonic
    mnemonic = @key_manager.generate_mnemonic(words: words)

    # Convert to seed
    seed_hex = @key_manager.mnemonic_to_seed(mnemonic)

    # Generate master key
    master_key = @key_manager.seed_to_master_key(seed_hex)

    # Derive account extended public key
    xpub = @key_manager.derive_account_xpub(master_key, account: 0)

    # Hash mnemonic for verification (never store plain mnemonic)
    mnemonic_hash = @key_manager.hash_mnemonic(mnemonic)

    # Create wallet record
    wallet = Wallet.create!(
      name: name,
      seed: seed_hex, # Will be encrypted by attr_encrypted
      mnemonic_hash: mnemonic_hash,
      master_public_key: xpub,
      address_index: 0
    )

    # Generate initial address pool (first 5 receive addresses)
    address_service = AddressService.new(wallet)
    address_service.generate_addresses(5)

    # Return wallet with mnemonic (ONLY time mnemonic is exposed)
    {
      wallet: wallet,
      mnemonic: mnemonic
    }
  ensure
    # Clear sensitive data from memory
    seed_hex = nil
    master_key = nil
  end

  # Calculate wallet balance
  # @param wallet [Wallet] The wallet to calculate balance for
  # @return [Hash] { confirmed: Decimal, unconfirmed: Decimal, total: Decimal }
  def calculate_balance(wallet)
    wallet.balance
  end

  # Recover wallet using mnemonic
  # @param wallet [Wallet] The wallet to recover
  # @param mnemonic [String] The recovery phrase
  # @return [Hash] Recovery results
  def recover_wallet(wallet, mnemonic)
    # Verify mnemonic matches stored hash
    unless @key_manager.verify_mnemonic(mnemonic, wallet.mnemonic_hash)
      raise InvalidMnemonicError, 'Mnemonic does not match wallet'
    end

    # Re-derive addresses and scan blockchain
    BlockchainRecoveryService.new(wallet, mnemonic).recover
  end

  # Get wallet by ID
  # @param wallet_id [Integer] Wallet ID
  # @return [Wallet]
  def find_wallet(wallet_id)
    Wallet.find(wallet_id)
  end

  # List all wallets
  # @return [ActiveRecord::Relation<Wallet>]
  def list_wallets
    Wallet.all
  end

  # Custom error for invalid mnemonic
  class InvalidMnemonicError < StandardError; end
end
