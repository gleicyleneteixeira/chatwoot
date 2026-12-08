# frozen_string_literal: true

module AiHub
  # Um modelo descoberto numa credencial (GET {base_url}/models).
  # `is_free` e `context_window` são o que o roteador usa para escolher:
  # só gratuitos entram na rota do v1, e a janela decide se a chamada cabe.
  class Model < ApplicationRecord
    self.table_name = 'ai_hub_models'

    belongs_to :credential, class_name: 'AiHub::Credential', foreign_key: :credential_id

    validates :model_id, presence: true, uniqueness: { scope: :credential_id }

    scope :free, -> { where(is_free: true) }
    scope :enabled, -> { where(enabled: true) }
    scope :fresh, -> { where(stale: false) }
    scope :usable, -> { enabled.fresh.free }

    def stat
      AiHub::ModelStat.find_by(credential_id: credential_id, model_id: model_id)
    end

    def in_cooldown?
      stat&.in_cooldown? || false
    end
  end
end
