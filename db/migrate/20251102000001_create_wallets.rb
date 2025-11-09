class CreateWallets < ActiveRecord::Migration[8.1]
  def change
    create_table :wallets do |t|
      t.string :name, null: false
      t.text :encrypted_seed, null: false
      t.string :encrypted_seed_iv, null: false
      t.string :mnemonic_hash, null: false
      t.text :master_public_key, null: false
      t.integer :address_index, default: 0, null: false

      t.timestamps
    end

    add_index :wallets, :name
    add_index :wallets, :mnemonic_hash, unique: true
  end
end
