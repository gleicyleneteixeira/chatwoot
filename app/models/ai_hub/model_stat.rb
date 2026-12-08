# frozen_string_literal: true

module AiHub
  # Uso e erro por par (credencial, modelo). É o que impede o roteador de
  # insistir num modelo morto: depois de 3 falhas seguidas, o modelo entra
  # em cooldown de 15 minutos e sai da fila até lá.
  class ModelStat < ApplicationRecord
    self.table_name = 'ai_hub_model_stats'

    COOLDOWN_FAILURES = 3
    COOLDOWN_WINDOW = 15.minutes

    belongs_to :credential, class_name: 'AiHub::Credential', foreign_key: :credential_id

    validates :model_id, presence: true, uniqueness: { scope: :credential_id }

    def self.for(credential_id:, model_id:)
      find_or_create_by!(credential_id: credential_id, model_id: model_id)
    end

    def in_cooldown?
      consecutive_failures >= COOLDOWN_FAILURES &&
        last_error_at.present? && last_error_at > COOLDOWN_WINDOW.ago
    end

    def record_success!(usage: nil, latency_ms: nil)
      increment!(:calls)
      increment!(:successes)
      update!(
        consecutive_failures: 0,
        last_success_at: Time.current,
        total_prompt_tokens: total_prompt_tokens + tokens_from(usage, 'prompt_tokens'),
        total_completion_tokens: total_completion_tokens + tokens_from(usage, 'completion_tokens'),
        total_latency_ms: total_latency_ms + (latency_ms || 0)
      )
    end

    def record_failure!(error:)
      increment!(:calls)
      increment!(:failures)
      update!(
        consecutive_failures: consecutive_failures + 1,
        last_error_at: Time.current,
        last_error: error.to_s.truncate(255)
      )
    end

    private

    def tokens_from(usage, key)
      return 0 if usage.blank?

      usage[key] || usage[key.to_sym] || 0
    end
  end
end
