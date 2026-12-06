# frozen_string_literal: true

class CreateAiHubTables < ActiveRecord::Migration[7.1]
  def change
    create_table :ai_hub_credentials do |t|
      t.references :account, null: true, foreign_key: true
      t.string :provider, null: false, default: ''
      t.string :label, null: false, default: ''
      t.string :base_url, null: false, default: ''
      t.string :api_key, null: false, default: ''
      t.boolean :enabled, null: false, default: true
      t.string :status, null: false, default: 'ok'
      t.string :last_error
      t.datetime :last_validated_at
      t.boolean :free_provider, null: false, default: false
      t.integer :default_context_window
      t.timestamps
    end
    add_index :ai_hub_credentials, %i[account_id provider label], unique: true

    create_table :ai_hub_models do |t|
      t.references :credential, null: false, foreign_key: { to_table: :ai_hub_credentials }
      t.string :model_id, null: false, default: ''
      t.string :display_name, null: false, default: ''
      t.boolean :is_free, null: false, default: false
      t.integer :context_window
      t.integer :max_output_tokens
      t.jsonb :pricing, null: false, default: {}
      t.jsonb :capabilities, null: false, default: {}
      t.boolean :enabled, null: false, default: true
      t.boolean :stale, null: false, default: false
      t.datetime :discovered_at
      t.timestamps
    end
    add_index :ai_hub_models, %i[credential_id model_id], unique: true

    create_table :ai_hub_model_stats do |t|
      t.references :credential, null: false, foreign_key: { to_table: :ai_hub_credentials }
      t.string :model_id, null: false, default: ''
      t.integer :calls, null: false, default: 0
      t.integer :successes, null: false, default: 0
      t.integer :failures, null: false, default: 0
      t.integer :consecutive_failures, null: false, default: 0
      t.datetime :last_error_at
      t.datetime :last_success_at
      t.string :last_error
      t.bigint :total_prompt_tokens, null: false, default: 0
      t.bigint :total_completion_tokens, null: false, default: 0
      t.bigint :total_latency_ms, null: false, default: 0
      t.timestamps
    end
    add_index :ai_hub_model_stats, %i[credential_id model_id], unique: true
  end
end
