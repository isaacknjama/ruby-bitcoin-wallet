class Wallet < ApplicationRecord
  has_many :addresses, dependent: :destroy
  has_many :transactions, dependent: :destroy

  # Encrypt the seed at rest using attr_encrypted
  attr_encrypted :seed,
    key: proc { Rails.application.credentials.dig(:wallet_encryption_key) || '8bde82eaf63b58f1d3e2d1648b3dda0c4df27f38e5520da3d02b5c161e3f1851' },
    algorithm: 'aes-256-gcm',
    mode: :per_attribute_iv,
    encode: true

  validates :name, presence: true
  validates :encrypted_seed, presence: true
  validates :master_public_key, presence: true
  validates :mnemonic_hash, presence: true, uniqueness: true
  validates :address_index, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  # Calculate wallet balance from transactions
  def balance
    {
      confirmed: confirmed_balance,
      unconfirmed: unconfirmed_balance,
      total: total_balance
    }
  end

  private

  def confirmed_balance
    incoming_confirmed = transactions.incoming.where('confirmations >= 1').unspent.sum(:amount)
    outgoing_confirmed = transactions.outgoing.where('confirmations >= 1').sum(:amount)
    incoming_confirmed - outgoing_confirmed
  end

  def unconfirmed_balance
    incoming_unconfirmed = transactions.incoming.where(confirmations: 0).unspent.sum(:amount)
    outgoing_unconfirmed = transactions.outgoing.where(confirmations: 0).sum(:amount)
    incoming_unconfirmed - outgoing_unconfirmed
  end

  def total_balance
    confirmed_balance + unconfirmed_balance
  end
end
