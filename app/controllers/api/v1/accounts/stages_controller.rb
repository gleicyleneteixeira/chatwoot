class Api::V1::Accounts::StagesController < Api::V1::Accounts::BaseController
  before_action :current_account
  before_action :fetch_stage, except: [:index, :create]
  before_action :check_authorization

  def index
    @stages = Current.account.stages.ordered
    @stages = @stages.where(pipeline_id: params[:pipeline_id]) if params[:pipeline_id].present?
  end

  def show; end

  def create
    @stage = Current.account.stages.create!(permitted_params)
  end

  def update
    # O nested attributes só atualiza a automação existente; sem registro,
    # criamos um em branco para o update preencher.
    if params[:stage]&.dig(:stage_automation_attributes).present? && @stage.stage_automation.nil?
      @stage.build_stage_automation
    end
    @stage.update!(permitted_params)
  end

  def destroy
    @stage.destroy!
    head :ok
  end

  private

  def fetch_stage
    @stage = Current.account.stages.find(params[:id])
  end

  def permitted_params
    params.require(:stage).permit(
      :name, :position, :pipeline_id,
      stage_automation_attributes: %i[
        move_enabled move_message reminder_enabled
        reminder_interval_value reminder_interval_unit reminder_message
      ]
    )
  end
end
