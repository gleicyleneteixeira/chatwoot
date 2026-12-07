# frozen_string_literal: true

class AddKanbanSalesFields < ActiveRecord::Migration[7.1]
  def change
    # Pontuação do lead: soma das regras de pontuação do funil; a
    # categoria (quente/morno/frio) é calculada a partir dela.
    add_column :deals, :score, :integer, null: false, default: 0
    # Origem do negócio: inbound (chegou), outbound (prospecção) ou outro.
    add_column :deals, :source, :string, null: false, default: 'other'
    # Tipo do contato no negócio: pessoa física ou jurídica.
    add_column :deals, :contact_type, :string, null: false, default: 'individual'
    add_column :deals, :company_name, :string, null: false, default: ''
    add_index :deals, %i[account_id source]
    add_index :deals, %i[account_id contact_type]

    # Origem que o funil atende (nulo = todas) e limites da pontuação.
    add_column :pipelines, :source, :string
    add_column :pipelines, :score_hot_threshold, :integer, null: false, default: 50
    add_column :pipelines, :score_warm_threshold, :integer, null: false, default: 20
  end
end
