module Llm::FeatureRouter
  class UnknownFeatureError < StandardError; end

  CAPTAIN_V2_ASSISTANT_MODEL = 'gpt-5.2'.freeze

  class << self
    def resolve(feature:, account: nil)
      feature_key = feature.to_s
      raise UnknownFeatureError, "Unknown LLM feature: #{feature_key}" unless Llm::Models.feature?(feature_key)

      # Escolha do Hub de IA: "Automático (Hub)" ou um modelo descoberto do
      # hub. Não é um modelo do catálogo llm.yml — devolve a rota do hub com
      # provider próprio para o roteador (e a tela) saberem que é o hub.
      override = account&.captain_models&.[](feature_key).presence
      if override.present? && hub_override?(account, override)
        return { feature: feature_key, provider: 'ai_hub', model: override, source: :account_override }
      end

      model = account_model_override(account, feature_key)
      source = model.present? ? :account_override : :default
      model ||= captain_v2_assistant_model(account, feature_key)
      model ||= Llm::Models.default_model_for(feature_key)

      {
        feature: feature_key,
        provider: Llm::Models.provider_for(model),
        model: model,
        source: source
      }
    end

    private

    def hub_override?(account, model)
      return true if model == AiHub::Router::HUB_AUTO_MODEL
      return false if account.blank?

      account.ai_hub_credentials.joins(:models)
             .where(ai_hub_models: { model_id: model, enabled: true }).exists?
    end

    def account_model_override(account, feature_key)
      model = account&.captain_models&.[](feature_key).presence
      return unless model
      return model if Llm::Models.valid_model_for?(feature_key, model)
    end

    def captain_v2_assistant_model(account, feature_key)
      return unless feature_key == 'assistant'
      return unless account&.feature_enabled?('captain_integration_v2')

      CAPTAIN_V2_ASSISTANT_MODEL
    end
  end
end
