# frozen_string_literal: true

class CreateStageAutomations < ActiveRecord::Migration[7.1]
  def change
    create_table :stage_automations do |t|
      t.references :account, null: false, foreign_key: true
      t.references :stage, null: false, foreign_key: true, index: { unique: true }
      t.boolean :move_enabled, null: false, default: false
      t.text :move_message, null: false, default: ''
      t.boolean :reminder_enabled, null: false, default: false
      t.integer :reminder_interval_value
      t.string :reminder_interval_unit
      t.text :reminder_message, null: false, default: ''
      t.timestamps
    end

    create_table :stage_reminder_deliveries do |t|
      t.references :deal, null: false, foreign_key: true
      t.references :stage, null: false, foreign_key: true
      t.datetime :sent_at, null: false
      t.timestamps
    end
    add_index :stage_reminder_deliveries, %i[deal_id stage_id sent_at]
  end
end
