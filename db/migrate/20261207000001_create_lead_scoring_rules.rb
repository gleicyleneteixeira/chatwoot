# frozen_string_literal: true

class CreateLeadScoringRules < ActiveRecord::Migration[7.1]
  def change
    create_table :lead_scoring_rules do |t|
      t.references :account, null: false, foreign_key: true
      t.references :pipeline, null: false, foreign_key: true
      t.string :name, null: false, default: ''
      t.boolean :enabled, null: false, default: true
      t.jsonb :condition, null: false, default: {}
      t.integer :points, null: false, default: 0
      t.integer :position, null: false, default: 1
      t.timestamps
    end
    add_index :lead_scoring_rules, %i[pipeline_id position]
  end
end
