# frozen_string_literal: true

class CreateDealCustomFieldDefinitions < ActiveRecord::Migration[7.1]
  def change
    create_table :deal_custom_field_definitions do |t|
      t.references :account, null: false, foreign_key: true
      t.references :pipeline, null: false, foreign_key: true
      t.string :name, null: false, default: ''
      t.integer :field_type, null: false, default: 0
      t.jsonb :options, null: false, default: []
      t.integer :position, null: false, default: 1
      t.timestamps
    end
    add_index :deal_custom_field_definitions, %i[pipeline_id position]
    add_index :deal_custom_field_definitions, %i[pipeline_id name], unique: true

    add_column :pipelines, :card_display, :jsonb, null: false, default: {}
  end
end
