# frozen_string_literal: true

class CreateDealNotes < ActiveRecord::Migration[7.1]
  def change
    create_table :deal_notes do |t|
      t.references :account, null: false, foreign_key: true
      t.references :deal, null: false, foreign_key: true
      t.references :user, null: false, foreign_key: true
      t.text :body, null: false, default: ''
      t.timestamps
    end
    add_index :deal_notes, %i[deal_id created_at]
  end
end
