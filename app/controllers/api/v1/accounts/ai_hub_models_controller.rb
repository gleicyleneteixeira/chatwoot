class Api::V1::Accounts::AiHubModelsController < Api::V1::Accounts::BaseController
  before_action :current_account
  before_action :fetch_credential
  before_action -> { check_authorization(AiHub::Model) }

  def index
    @models = @credential.models.order(:model_id)
    @stats = AiHub::ModelStat.where(credential_id: @credential.id).index_by(&:model_id)
  end

  def update
    @model = @credential.models.find(params[:id])
    @model.update!(model_params)
  end

  private

  def fetch_credential
    @credential = Current.account.ai_hub_credentials.find(params[:ai_hub_credential_id])
  end

  def model_params
    params.require(:ai_hub_model).permit(:enabled)
  end
end
