class Api::V1::Accounts::PipelinesController < Api::V1::Accounts::BaseController
  before_action :current_account
  before_action :fetch_pipeline, except: [:index, :create]
  before_action :check_authorization

  def index
    @pipelines = Current.account.pipelines.ordered.includes({ stages: :stage_automation }, :deal_custom_field_definitions)
  end

  def show; end

  def create
    @pipeline = Current.account.pipelines.create!(permitted_params)
  end

  def update
    @pipeline.update!(permitted_params)
  end

  def destroy
    if @pipeline.deals.open.exists?
      render json: { message: 'Não é possível excluir o funil porque há negócios abertos nele.' },
             status: :unprocessable_entity
    else
      @pipeline.destroy!
      head :ok
    end
  end

  private

  def fetch_pipeline
    @pipeline = Current.account.pipelines.find(params[:id])
  end

  def permitted_params
    params.require(:pipeline).permit(
      :name, :position, card_display: {},
      stages_attributes: [:id, :name, :position, :_destroy]
    )
  end
end
