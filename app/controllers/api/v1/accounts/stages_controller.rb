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
    params.require(:stage).permit(:name, :position, :pipeline_id)
  end
end
