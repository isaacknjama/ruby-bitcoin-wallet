class CreateTransactions < ActiveRecord::Migration[8.1]
  def change
    create_table :transactions do |t|
      t.references :wallet, null: false, foreign_key: true
      t.references :address, null: false, foreign_key: true
      t.string :txid, null: false
      t.string :direction, null: false
      t.decimal :amount, precision: 16, scale: 8, null: false
      t.integer :confirmations, default: 0, null: false
      t.integer :block_height
      t.boolean :spent, default: false, null: false
      t.integer :vout
      t.text :raw_transaction
      t.string :status, default: 'pending', null: false

      t.timestamps
    end

    add_index :transactions, :txid
    add_index :transactions, [:txid, :vout, :wallet_id], unique: true, name: 'index_transactions_on_txid_vout_wallet'
    add_index :transactions, :direction
    add_index :transactions, :status
    add_index :transactions, :spent
  end
end
