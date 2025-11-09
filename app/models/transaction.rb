class Transaction < ApplicationRecord
  belongs_to :wallet
  belongs_to :address

  DIRECTIONS = %w[incoming outgoing].freeze
  STATUSES = %w[pending confirmed failed].freeze

  validates :txid, presence: true
  validates :direction, presence: true, inclusion: { in: DIRECTIONS }
  validates :amount, presence: true, numericality: { greater_than: 0 }
  validates :status, presence: true, inclusion: { in: STATUSES }
  validates :confirmations, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  # Ensure uniqueness of txid + vout combination per wallet
  validates :txid, uniqueness: { scope: [:vout, :wallet_id] }

  # Scopes for querying transactions
  scope :incoming, -> { where(direction: 'incoming') }
  scope :outgoing, -> { where(direction: 'outgoing') }
  scope :confirmed, -> { where('confirmations >= 1') }
  scope :unconfirmed, -> { where(confirmations: 0) }
  scope :unspent, -> { where(spent: false) }
  scope :recent, -> { order(created_at: :desc) }

  # Mark transaction as confirmed when it has confirmations
  def confirmed?
    confirmations >= 1 && status == 'confirmed'
  end

  # Update confirmation count and status
  def update_confirmations(new_confirmations)
    update(
      confirmations: new_confirmations,
      status: new_confirmations >= 1 ? 'confirmed' : 'pending'
    )
  end
end
