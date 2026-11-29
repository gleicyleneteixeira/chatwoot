class Api::V1::Accounts::PipelinesController < Api::V1::Accounts::BaseController
  before_action :current_account
  before_action :fetch_pipeline, except: [:index, :create]
  before_action :check_authorization

  def index
    @pipelines = Current.account.pipelines.ordered.includes(:stages)
  end

  def show; end

  def create
    @pipeline = Current.account.pipelines.create!(permitted_params)
  end

  def update
    @pipeline.update!(permitted_params)
  end

  def destroy
    @pipeline.destroy!
    head :ok
  end

  private

  def fetch_pipeline
    @pipeline = Current.account.pipelines.find(params[:id])
  end

  def permitted_params
    params.require(:pipeline).permit(
      :name, :position,
      stages_attributes: [:id, :name, :position, :_destroy]
    )
  end
end
