# frozen_string_literal: true

class AiHub::ModelDiscoveryJob < ApplicationJob
  queue_as :scheduled_jobs

  # Re-descobre os modelos de uma credencial (quando chamado com id) ou de
  # todas as credenciais ativas (sem id, na rotina noturna). Um modelo que
  # some da lista do provedor vira `stale` e sai da fila do roteador.
  def perform(credential_id = nil)
    scope = AiHub::Credential.enabled
    scope = scope.where(id: credential_id) if credential_id.present?

    scope.find_each do |credential|
      AiHub::ModelDiscoveryService.new(credential).perform
    rescue StandardError => e
      Rails.logger.error("[ai-hub-discovery] credential=#{credential.id} #{e.class}: #{e.message}")
    end
  end
end
