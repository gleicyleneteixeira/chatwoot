class Api::V1::Accounts::Captain::PreferencesController < Api::V1::Accounts::BaseController
  before_action :current_account
  before_action :authorize_account_update, only: [:update]

  def show
    render json: preferences_payload
  end

  def update
    params_to_update = captain_params
    @current_account.captain_models = params_to_update[:captain_models] if params_to_update.key?(:captain_models)
    @current_account.captain_features = params_to_update[:captain_features] if params_to_update.key?(:captain_features)
    @current_account.save!

    render json: preferences_payload
  end

  private

  def preferences_payload
    {
      providers: Llm::Models.providers,
      models: Llm::Models.models,
      features: features_with_account_preferences
    }
  end

  def authorize_account_update
    authorize @current_account, :update?
  end

  def captain_params
    permitted = {}
    permitted[:captain_models] = merged_captain_models if params[:captain_models].present?
    permitted[:captain_features] = merged_captain_features if params[:captain_features].present?
    permitted
  end

  def merged_captain_models
    existing_models = @current_account.captain_models || {}
    existing_models.merge(permitted_captain_models).compact_blank.presence
  end

  def merged_captain_features
    existing_features = @current_account.captain_features || {}
    existing_features.merge(permitted_captain_features)
  end

  def permitted_captain_models
    params.require(:captain_models).permit(*captain_feature_keys).to_h.stringify_keys
  end

  def permitted_captain_features
    params.require(:captain_features).permit(*captain_feature_keys).to_h.stringify_keys
  end

  def captain_feature_keys
    Llm::Models.feature_keys.map(&:to_sym)
  end

  # Features que o Hub de IA já atende no v1 (Captain v1 + Editor). Só o
  # dropdown delas ganha a opção "Automático (Hub)" e os modelos
  # descobertos do hub — as demais features continuam no catálogo
  # estático até serem plugadas (frente 6).
  HUB_FEATURES = %w[editor label_suggestion].freeze

  def features_with_account_preferences
    preferences = Current.account.captain_preferences
    account_features = preferences[:features] || {}
    hub_available = AiHub::Router.available?(account: Current.account)
    hub_entries = hub_available ? hub_model_entries : []

    Llm::Models.feature_keys.index_with do |feature_key|
      config = Llm::Models.feature_config(feature_key)
      route = Llm::FeatureRouter.resolve(feature: feature_key, account: Current.account)
      override = Current.account.captain_models&.[](feature_key)
      hub_feature = HUB_FEATURES.include?(feature_key) && hub_entries.any?
      hub_default = hub_feature && override.blank?
      selected = hub_default ? AiHub::Router::HUB_AUTO_MODEL : route[:model]
      config.merge(
        models: hub_feature ? hub_entries + config[:models] : config[:models],
        default: hub_default ? AiHub::Router::HUB_AUTO_MODEL : default_model_for(feature_key),
        enabled: account_features[feature_key] == true,
        model: selected,
        selected: selected,
        provider: selected == AiHub::Router::HUB_AUTO_MODEL ? 'ai_hub' : route[:provider],
        source: route[:source]
      )
    end
  end

  def hub_model_entries
    auto = {
      id: AiHub::Router::HUB_AUTO_MODEL,
      display_name: I18n.t('captain.hub_auto'),
      provider: 'ai_hub',
      coming_soon: false,
      credit_multiplier: 0
    }
    discovered = AiHub::Credential.for_account(Current.account).usable.includes(:models).flat_map do |credential|
      credential.models.usable.map do |model|
        {
          id: model.model_id,
          display_name: model.display_name.presence || model.model_id,
          provider: 'ai_hub',
          coming_soon: false,
          credit_multiplier: 0
        }
      end
    end
    [auto, *discovered.uniq { |entry| entry[:id] }]
  end

  def default_model_for(feature_key)
    return Llm::FeatureRouter::CAPTAIN_V2_ASSISTANT_MODEL if feature_key == 'assistant' && Current.account.feature_enabled?('captain_integration_v2')

    Llm::Models.default_model_for(feature_key)
  end
end
