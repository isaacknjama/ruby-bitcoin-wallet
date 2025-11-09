class AddressService
  def initialize(wallet)
    @wallet = wallet
    @key_manager = KeyManager.new(determine_network)
  end

  # Generate new receive addresses
  # @param count [Integer] Number of addresses to generate
  # @param change [Boolean] Whether to generate change addresses (false = receive)
  # @return [Array<Address>] Generated addresses
  def generate_addresses(count, change: false)
    addresses = []
    change_index = change ? 1 : 0

    count.times do
      address_index = @wallet.address_index
      address_info = @key_manager.derive_address_from_xpub(
        @wallet.master_public_key,
        change: change_index,
        index: address_index
      )

      address = @wallet.addresses.create!(
        address: address_info[:address],
        derivation_path: build_full_path(change_index, address_index),
        address_index: address_index
      )

      addresses << address

      # Increment wallet's address index
      @wallet.increment!(:address_index)
    end

    addresses
  end

  # Generate a single new receive address
  # @param label [String] Optional label for the address
  # @return [Address]
  def generate_new_address(label: nil)
    address = generate_addresses(1, change: false).first
    address.update(label: label) if label
    address
  end

  # Generate a change address for transactions
  # @return [Address]
  def generate_change_address
    generate_addresses(1, change: true).first
  end

  # Find unused addresses (following BIP44 gap limit)
  # @param limit [Integer] Gap limit (default: 20)
  # @return [Array<Address>] Unused addresses
  def find_unused_addresses(limit: 20)
    @wallet.addresses
      .where.not(id: Transaction.select(:address_id))
      .limit(limit)
  end

  # Ensure wallet has minimum number of unused addresses
  # @param min_unused [Integer] Minimum number of unused addresses to maintain
  def maintain_address_pool(min_unused: 20)
    unused_count = find_unused_addresses(limit: min_unused + 10).count

    if unused_count < min_unused
      generate_addresses(min_unused - unused_count)
    end
  end

  # Get all addresses for wallet
  # @return [ActiveRecord::Relation<Address>]
  def list_addresses
    @wallet.addresses.order(address_index: :asc)
  end

  # Find address by Bitcoin address string
  # @param address_string [String] The Bitcoin address
  # @return [Address, nil]
  def find_by_address(address_string)
    @wallet.addresses.find_by(address: address_string)
  end

  private

  # Build full derivation path including account
  # @param change [Integer] 0 for receive, 1 for change
  # @param index [Integer] Address index
  # @return [String] Full derivation path
  def build_full_path(change, index)
    coin_type = determine_network == :mainnet ? 0 : 1
    "m/84'/#{coin_type}'/0'/#{change}/#{index}"
  end

  # Determine network from wallet or environment
  # @return [Symbol] :mainnet, :testnet, or :regtest
  def determine_network
    # For now, default to regtest. In production, this would check Rails.env
    # or a wallet-specific network setting
    :regtest
  end
end
