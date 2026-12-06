class Api::V1::Accounts::AiHubCredentialsController < Api::V1::Accounts::BaseController
  before_action :current_account
  before_action :fetch_credential, except: [:index, :create]
  before_action -> { check_authorization(AiHub::Credential) }

  def index
    @credentials = Current.account.ai_hub_credentials.includes(:models).order(:provider, :label)
    @encryption_configured = Chatwoot.encryption_configured?
  end

  def show; end

  # Ao salvar, a chave é validada via GET /models e os modelos já são
  # descobertos — sem a usuária precisar configurar mais nada. Chave inválida
  # (401) não salva; erro de rede salva com status 'error' (a chave pode estar
  # certa; a descoberta pode ser repetida depois na tela).
  def create
    return render_encryption_required unless Chatwoot.encryption_configured?

    @credential = Current.account.ai_hub_credentials.new(credential_params)
    fetch = AiHub::ModelDiscoveryService.new(@credential).fetch_models
    return render_invalid_key if fetch[:status] == :invalid

    @credential.status = fetch[:status] == :ok ? 'ok' : 'error'
    @credential.last_error = fetch[:error] if fetch[:status] == :error
    @credential.last_validated_at = Time.current if fetch[:status] == :ok
    @credential.save!
    @discovery = AiHub::ModelDiscoveryService.new(@credential).sync!(fetch[:data]) if fetch[:status] == :ok
  end

  def update
    key_changed = credential_params[:api_key].present?
    @credential.assign_attributes(credential_params)

    if key_changed
      return render_encryption_required unless Chatwoot.encryption_configured?

      fetch = AiHub::ModelDiscoveryService.new(@credential).fetch_models
      return render_invalid_key if fetch[:status] == :invalid

      @credential.status = fetch[:status] == :ok ? 'ok' : 'error'
      @credential.last_error = fetch[:status] == :error ? fetch[:error] : nil
      @credential.last_validated_at = Time.current if fetch[:status] == :ok
    end

    @credential.save!
    return unless key_changed && fetch[:status] == :ok

    @discovery = AiHub::ModelDiscoveryService.new(@credential).sync!(fetch[:data])
  end

  def destroy
    @credential.destroy!
    head :ok
  end

  def test_connection
    fetch = AiHub::ModelDiscoveryService.new(@credential).fetch_models
    if fetch[:status] == :invalid
      @credential.update!(status: 'invalid', last_error: 'Invalid API key')
    elsif fetch[:status] == :error
      @credential.update!(status: 'error', last_error: fetch[:error])
    else
      @credential.update!(status: 'ok', last_validated_at: Time.current, last_error: nil)
    end
    render json: { status: @credential.status, models_count: fetch[:status] == :ok ? fetch[:data].size : 0 }
  end

  def discover_models
    @discovery = AiHub::ModelDiscoveryService.new(@credential).perform
    render json: {
      status: @credential.status, discovered: @discovery[:discovered],
      free: @discovery[:free], error: @discovery[:error]
    }
  end

  private

  def fetch_credential
    @credential = Current.account.ai_hub_credentials.find(params[:id])
  end

  def credential_params
    params.require(:ai_hub_credential).permit(
      :provider, :label, :base_url, :api_key, :enabled,
      :free_provider, :default_context_window
    )
  end

  def render_encryption_required
    render json: { message: 'Active Record encryption is not configured' }, status: :unprocessable_entity
  end

  def render_invalid_key
    render json: { message: 'Invalid API key' }, status: :unprocessable_entity
  end
end
