class CreateConversationFlows < ActiveRecord::Migration[7.1]
  def change
    create_table :conversation_flows do |t|
      t.references :account, null: false, foreign_key: true
      t.references :inbox, foreign_key: true
      t.string :name, null: false, default: ''
      t.string :trigger_type, null: false, default: 'conversation_created'
      t.string :webhook_token
      t.boolean :active, null: false, default: true

      t.timestamps
    end
    add_index :conversation_flows, [:account_id, :name], unique: true

    create_table :conversation_flow_steps do |t|
      t.references :conversation_flow, null: false, foreign_key: true
      t.string :block_type, null: false, default: 'send_text'
      t.integer :position, null: false, default: 1
      t.jsonb :config, null: false, default: {}
      t.references :next_step, foreign_key: { to_table: :conversation_flow_steps }
      t.references :true_step, foreign_key: { to_table: :conversation_flow_steps }
      t.references :false_step, foreign_key: { to_table: :conversation_flow_steps }

      t.timestamps
    end
    add_index :conversation_flow_steps, [:conversation_flow_id, :position]

    create_table :conversation_flow_runs do |t|
      t.references :account, null: false, foreign_key: true
      t.references :conversation_flow, null: false, foreign_key: true
      t.references :conversation, null: false, foreign_key: true
      t.string :status, null: false, default: 'active'
      t.references :current_step, foreign_key: { to_table: :conversation_flow_steps }
      t.jsonb :data, null: false, default: {}

      t.timestamps
    end
    add_index :conversation_flow_runs, [:conversation_id, :status]
  end
end
