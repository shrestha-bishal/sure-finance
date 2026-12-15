# frozen_string_literal: true

class CreateSuresyncItemsAndAccounts < ActiveRecord::Migration[8.1]
  def change
    create_table :suresync_items, id: :uuid do |t|
      t.references :family, null: false, foreign_key: true, type: :uuid
      t.text :access_url
      t.string :name, null: false
      t.string :status, default: "good", null: false
      t.boolean :scheduled_for_deletion, default: false, null: false
      t.boolean :pending_account_setup, default: false, null: false
      t.jsonb :raw_payload

      t.timestamps

      t.index :status
    end

    create_table :suresync_accounts, id: :uuid do |t|
      t.references :suresync_item, null: false, foreign_key: true, type: :uuid
      t.string :account_id
      t.string :name, null: false
      t.string :currency, null: false
      t.decimal :current_balance, precision: 19, scale: 4
      t.string :account_type
      t.string :account_status
      t.jsonb :institution_metadata
      t.jsonb :raw_payload
      t.jsonb :raw_transactions_payload

      t.timestamps

      t.index :account_id
      t.index [ :suresync_item_id, :account_id ], unique: true,
              where: "account_id IS NOT NULL", name: "idx_unique_suresync_account_per_item"
    end
  end
end
