# frozen_string_literal: true

class CreateProducts < ActiveRecord::Migration[7.1]
  def change
    create_table :products do |t|
      t.references :account, null: false, foreign_key: true, index: true
      t.string :name, null: false
      t.text :description
      t.integer :amount, null: false, default: 0
      t.boolean :active, null: false, default: true

      t.timestamps
    end

    create_table :deal_products do |t|
      t.references :deal, null: false, foreign_key: true, index: true
      t.references :product, null: false, foreign_key: true, index: true
      t.integer :quantity, null: false, default: 1
      t.integer :unit_amount_cents, null: false, default: 0

      t.timestamps
    end
    add_index :deal_products, [:deal_id, :product_id], unique: true

    add_column :deals, :value_mode, :string, null: false, default: 'manual'
  end
end
