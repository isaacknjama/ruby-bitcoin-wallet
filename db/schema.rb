# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2025_11_02_000003) do
  create_table "addresses", force: :cascade do |t|
    t.string "address", null: false
    t.integer "address_index", null: false
    t.datetime "created_at", null: false
    t.string "derivation_path", null: false
    t.string "label"
    t.datetime "last_checked_at"
    t.datetime "updated_at", null: false
    t.integer "wallet_id", null: false
    t.index ["address"], name: "index_addresses_on_address", unique: true
    t.index ["wallet_id", "address_index"], name: "index_addresses_on_wallet_id_and_address_index", unique: true
    t.index ["wallet_id"], name: "index_addresses_on_wallet_id"
  end

  create_table "transactions", force: :cascade do |t|
    t.integer "address_id", null: false
    t.decimal "amount", precision: 16, scale: 8, null: false
    t.integer "block_height"
    t.integer "confirmations", default: 0, null: false
    t.datetime "created_at", null: false
    t.string "direction", null: false
    t.text "raw_transaction"
    t.boolean "spent", default: false, null: false
    t.string "status", default: "pending", null: false
    t.string "txid", null: false
    t.datetime "updated_at", null: false
    t.integer "vout"
    t.integer "wallet_id", null: false
    t.index ["address_id"], name: "index_transactions_on_address_id"
    t.index ["direction"], name: "index_transactions_on_direction"
    t.index ["spent"], name: "index_transactions_on_spent"
    t.index ["status"], name: "index_transactions_on_status"
    t.index ["txid", "vout", "wallet_id"], name: "index_transactions_on_txid_vout_wallet", unique: true
    t.index ["txid"], name: "index_transactions_on_txid"
    t.index ["wallet_id"], name: "index_transactions_on_wallet_id"
  end

  create_table "wallets", force: :cascade do |t|
    t.integer "address_index", default: 0, null: false
    t.datetime "created_at", null: false
    t.text "encrypted_seed", null: false
    t.string "encrypted_seed_iv", null: false
    t.text "master_public_key", null: false
    t.string "mnemonic_hash", null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index ["mnemonic_hash"], name: "index_wallets_on_mnemonic_hash", unique: true
    t.index ["name"], name: "index_wallets_on_name"
  end

  add_foreign_key "addresses", "wallets"
  add_foreign_key "transactions", "addresses"
  add_foreign_key "transactions", "wallets"
end
