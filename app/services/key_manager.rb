require 'bip_mnemonic'
require 'bitcoin'

class KeyManager
  # Network constants for BIP44 derivation
  # m / purpose' / coin_type' / account' / change / address_index
  # purpose: 84' for Native Segwit (bc1...)
  # coin_type: 0' for mainnet, 1' for testnet/regtest
  COIN_TYPE_MAINNET = 0
  COIN_TYPE_TESTNET = 1

  def initialize(network = :regtest)
    @network = network
    @coin_type = network == :mainnet ? COIN_TYPE_MAINNET : COIN_TYPE_TESTNET
    Bitcoin.network = network
  end

  # Generate a new BIP39 mnemonic phrase
  # @param words [Integer] Number of words (12 or 24)
  # @return [String] The mnemonic phrase
  def generate_mnemonic(words: 12)
    bits = words == 24 ? 256 : 128
    BipMnemonic.generate(bits: bits)
  end

  # Convert mnemonic to seed
  # @param mnemonic [String] The BIP39 mnemonic phrase
  # @param passphrase [String] Optional BIP39 passphrase
  # @return [String] Hex-encoded seed
  def mnemonic_to_seed(mnemonic, passphrase: '')
    seed_bytes = BipMnemonic.to_seed(mnemonic: mnemonic, passphrase: passphrase)
    seed_bytes.unpack1('H*')
  end

  # Generate master key from seed
  # @param seed_hex [String] Hex-encoded seed
  # @return [Bitcoin::ExtKey] Master extended key
  def seed_to_master_key(seed_hex)
    Bitcoin::ExtKey.generate_master(seed_hex)
  end

  # Derive account-level extended public key (xpub)
  # m/84'/1'/0' for regtest native segwit
  # @param master_key [Bitcoin::ExtKey] Master extended key
  # @param account [Integer] Account number (default: 0)
  # @return [String] Extended public key (xpub)
  def derive_account_xpub(master_key, account: 0)
    # BIP84 path: m/84'/coin_type'/account'
    path = "m/84'/#{@coin_type}'/#{account}'"
    account_key = master_key.derive(path)
    account_key.ext_pubkey
  end

  # Derive a specific address from master key
  # @param master_key [Bitcoin::ExtKey] Master extended key
  # @param account [Integer] Account number
  # @param change [Integer] 0 for receive, 1 for change
  # @param index [Integer] Address index
  # @return [Hash] Address info with :address, :derivation_path, :pubkey
  def derive_address(master_key, account: 0, change: 0, index: 0)
    path = "m/84'/#{@coin_type}'/#{account}'/#{change}/#{index}"
    derived_key = master_key.derive(path)

    {
      address: derived_key.addr,
      derivation_path: path,
      pubkey: derived_key.pub,
      index: index
    }
  end

  # Derive address from extended public key (doesn't require private key)
  # @param xpub [String] Extended public key
  # @param change [Integer] 0 for receive, 1 for change
  # @param index [Integer] Address index
  # @return [Hash] Address info
  def derive_address_from_xpub(xpub, change: 0, index: 0)
    ext_pubkey = Bitcoin::ExtPubkey.from_base58(xpub)
    derived = ext_pubkey.derive(change).derive(index)

    {
      address: derived.addr,
      derivation_path: "M/#{change}/#{index}", # M indicates public derivation
      pubkey: derived.pub,
      index: index
    }
  end

  # Hash a mnemonic for storage verification
  # @param mnemonic [String] The mnemonic phrase
  # @return [String] SHA256 hex digest
  def hash_mnemonic(mnemonic)
    Digest::SHA256.hexdigest(mnemonic)
  end

  # Verify mnemonic matches stored hash
  # @param mnemonic [String] The mnemonic to verify
  # @param stored_hash [String] The stored hash
  # @return [Boolean]
  def verify_mnemonic(mnemonic, stored_hash)
    hash_mnemonic(mnemonic) == stored_hash
  end

  # Sign a transaction input
  # @param master_key [Bitcoin::ExtKey] Master extended key
  # @param tx [Bitcoin::Protocol::Tx] Transaction to sign
  # @param input_index [Integer] Index of input to sign
  # @param derivation_path [String] Path to derive signing key
  # @param prev_out_value [Integer] Value of previous output in satoshis
  # @return [Bitcoin::Protocol::Tx] Signed transaction
  def sign_transaction_input(master_key, tx, input_index, derivation_path, prev_out_value)
    signing_key = master_key.derive(derivation_path)

    # Create signature hash for this input
    sig_hash = tx.signature_hash_for_input(
      input_index,
      prev_out_value,
      signing_key.to_p2wpkh_p2sh_script
    )

    # Sign the hash
    signature = signing_key.key.sign(sig_hash)

    # Add signature and pubkey to witness
    tx.in[input_index].script_witness.stack = [
      signature + [Bitcoin::SIGHASH_TYPE[:all]].pack('C'),
      signing_key.pub.htb
    ]

    tx
  end
end
