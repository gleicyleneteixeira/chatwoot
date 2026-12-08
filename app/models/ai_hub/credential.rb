# frozen_string_literal: true

module AiHub
  # Uma chave de IA colada pela usuária no Hub (OpenRouter, Groq ou outro
  # endpoint OpenAI-compatível). A chave é cifrada com ActiveRecord Encryption;
  # sem as 3 envs ACTIVE_RECORD_ENCRYPTION_* o hub recusa salvar (ver validação
  # abaixo e o aviso na tela). A chave nunca é devolvida inteira pela API.
  class Credential < ApplicationRecord
    self.table_name = 'ai_hub_credentials'

    PROVIDERS = {
      'openrouter' => 'https://openrouter.ai/api/v1',
      'groq' => 'https://api.groq.com/openai/v1',
      'openai_compatible' => nil
    }.freeze

    STATUSES = %w[ok invalid error].freeze

    encrypts :api_key

    belongs_to :account, optional: true
    has_many :models, class_name: 'AiHub::Model', foreign_key: :credential_id, dependent: :destroy
    has_many :model_stats, class_name: 'AiHub::ModelStat', foreign_key: :credential_id, dependent: :destroy

    before_validation :assign_default_base_url

    validates :provider, presence: true, inclusion: { in: PROVIDERS.keys }
    validates :label, presence: true, uniqueness: { scope: %i[account_id provider] }
    validates :base_url, presence: true
    validates :api_key, presence: true
    validates :status, inclusion: { in: STATUSES }
    validate :encryption_configured
    validate :base_url_is_http

    scope :enabled, -> { where(enabled: true) }
    scope :usable, -> { enabled.where(status: 'ok') }
    scope :for_account, ->(account) { where(account_id: [account&.id, nil]) }

    # Últimos 4 dígitos, para a tela mostrar qual chave é sem expor a chave.
    def masked_key
      return '' if api_key.blank?

      "••••••••#{api_key.last(4)}"
    end

    def free_models
      models.where(is_free: true)
    end

    private

    def assign_default_base_url
      return if base_url.present?

      self.base_url = PROVIDERS[provider]
    end

    def encryption_configured
      return if Chatwoot.encryption_configured?

      errors.add(:base, 'Active Record encryption is not configured')
    end

    def base_url_is_http
      return if base_url.blank?

      uri = URI.parse(base_url)
      errors.add(:base_url, 'must be a valid http(s) URL') unless uri.is_a?(URI::HTTP) && uri.host.present?
    rescue URI::InvalidURIError
      errors.add(:base_url, 'must be a valid http(s) URL')
    end
  end
end
