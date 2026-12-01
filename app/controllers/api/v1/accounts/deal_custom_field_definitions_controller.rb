class Api::V1::Accounts::DealCustomFieldDefinitionsController < Api::V1::Accounts::BaseController
  before_action :current_account
  before_action :fetch_definition, except: [:index, :create]
  before_action :check_authorization

  def index
    @definitions = Current.account.deal_custom_field_definitions.ordered
    @definitions = @definitions.where(pipeline_id: params[:pipeline_id]) if params[:pipeline_id].present?
  end

  def show; end

  def create
    @definition = Current.account.deal_custom_field_definitions.create!(permitted_params)
  end

  def update
    @definition.update!(permitted_params)
  end

  def destroy
    @definition.destroy!
    head :ok
  end

  private

  def fetch_definition
    @definition = Current.account.deal_custom_field_definitions.find(params[:id])
  end

  def permitted_params
    params.require(:deal_custom_field_definition).permit(
      :name, :field_type, :position, :pipeline_id, options: []
    )
  end
end
