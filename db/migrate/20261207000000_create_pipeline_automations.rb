# frozen_string_literal: true

class CreatePipelineAutomations < ActiveRecord::Migration[7.1]
  def change
    create_table :pipeline_automations do |t|
      t.references :account, null: false, foreign_key: true
      t.references :pipeline, null: false, foreign_key: true
      t.string :name, null: false, default: ''
      t.boolean :enabled, null: false, default: true
      t.string :trigger, null: false, default: ''
      t.jsonb :trigger_config, null: false, default: {}
      t.jsonb :conditions, null: false, default: []
      t.jsonb :actions, null: false, default: []
      t.timestamps
    end
    add_index :pipeline_automations, %i[pipeline_id enabled]

    # Uma execução por (regra, negócio, chave): os gatilhos de tempo
    # (tarefa vencida, negócio parado) rodam no job de hora em hora, e a
    # chave impede disparar duas vezes para o mesmo fato — ex.:
    # "task:12" (tarefa 12 venceu) ou "stalled:1700000000" (parado desde
    # a última troca de etapa). Ao mover de etapa, a chave muda e a regra
    # pode disparar de novo na etapa nova.
    create_table :pipeline_automation_runs do |t|
      t.references :pipeline_automation, null: false, foreign_key: true
      t.references :deal, null: false, foreign_key: true
      t.string :dedup_key, null: false, default: ''
      t.timestamps
    end
    add_index :pipeline_automation_runs,
              %i[pipeline_automation_id deal_id dedup_key],
              unique: true,
              name: 'index_automation_runs_on_rule_deal_key'
  end
end
