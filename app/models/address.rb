class Address < ApplicationRecord
  belongs_to :wallet
  has_many :transactions, dependent: :destroy

  validates :address, presence: true, uniqueness: true
  validates :derivation_path, presence: true
  validates :address_index, presence: true, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :wallet_id, presence: true

  # Calculate balance for this specific address
  def balance
    transactions.where(spent: false).sum(:amount)
  end

  # Check if this address has any transactions
  def used?
    transactions.any?
  end
end
