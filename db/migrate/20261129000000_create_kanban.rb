# frozen_string_literal: true

class CreateKanban < ActiveRecord::Migration[7.1]
  def change
    create_table :pipelines do |t|
      t.references :account, null: false, foreign_key: true
      t.string :name, null: false, default: ''
      t.integer :position, null: false, default: 1
      t.timestamps
    end
    add_index :pipelines, %i[account_id position]
    add_index :pipelines, %i[account_id name], unique: true

    create_table :stages do |t|
      t.references :account, null: false, foreign_key: true
      t.references :pipeline, null: false, foreign_key: true
      t.string :name, null: false, default: ''
      t.integer :position, null: false, default: 1
      t.timestamps
    end
    add_index :stages, %i[pipeline_id position]

    create_table :deals do |t|
      t.references :account, null: false, foreign_key: true
      t.references :pipeline, null: false, foreign_key: true
      t.references :stage, null: false, foreign_key: true
      t.references :contact, null: false, foreign_key: true
      t.references :conversation, foreign_key: true
      t.references :creator, foreign_key: { to_table: :users }
      t.references :assignee, foreign_key: { to_table: :users }
      t.string :name, null: false, default: ''
      t.integer :status, null: false, default: 0
      t.integer :priority_level, null: false, default: 0
      t.integer :position, null: false, default: 1
      t.bigint :amount_in_cents, null: false, default: 0
      t.string :lost_reason, null: false, default: ''
      t.datetime :won_at
      t.datetime :lost_at
      t.jsonb :custom_attributes, null: false, default: {}
      t.timestamps
    end
    add_index :deals, %i[stage_id position]
    add_index :deals, %i[account_id status]
    # Não adicionar índice simples em conversation_id: t.references :conversation
    # acima já cria index_deals_on_conversation_id, e um add_index duplicado
    # derruba o migrate com PG::DuplicateTable e o app fica reiniciando.

    create_table :events do |t|
      t.references :account, null: false, foreign_key: true
      t.references :deal, foreign_key: true
      t.references :contact, null: false, foreign_key: true
      t.string :kind, null: false, default: 'note'
      t.string :title, null: false, default: ''
      t.text :content
      t.datetime :scheduled_at
      t.datetime :done_at
      t.boolean :auto_done, null: false, default: false
      t.integer :status
      t.timestamps
    end
    add_index :events, %i[deal_id scheduled_at]
    add_index :events, %i[contact_id scheduled_at]
  end
end
