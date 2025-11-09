class CreateAddresses < ActiveRecord::Migration[8.1]
  def change
    create_table :addresses do |t|
      t.references :wallet, null: false, foreign_key: true
      t.string :address, null: false
      t.string :derivation_path, null: false
      t.integer :address_index, null: false
      t.string :label
      t.datetime :last_checked_at

      t.timestamps
    end

    add_index :addresses, :address, unique: true
    add_index :addresses, [:wallet_id, :address_index], unique: true
  end
end
