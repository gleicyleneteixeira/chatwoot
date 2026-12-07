class Api::V1::Accounts::PipelineAutomationsController < Api::V1::Accounts::BaseController
  before_action :current_account
  before_action :fetch_pipeline
  before_action :fetch_automation, except: [:index, :create]
  before_action :check_authorization

  def index
    @pipeline_automations = @pipeline.pipeline_automations.ordered
  end

  def show; end

  def create
    @pipeline_automation = @pipeline.pipeline_automations.new(permitted_params)
    @pipeline_automation.account = Current.account
    @pipeline_automation.save!
  end

  def update
    @pipeline_automation.update!(permitted_params)
  end

  def destroy
    @pipeline_automation.destroy!
    head :ok
  end

  private

  def fetch_pipeline
    @pipeline = Current.account.pipelines.find(params[:pipeline_id])
  end

  def fetch_automation
    @pipeline_automation = @pipeline.pipeline_automations.find(params[:id])
  end

  def permitted_params
    params.require(:pipeline_automation).permit(
      :name, :enabled, :trigger,
      trigger_config: {},
      conditions: [:field, :operator, :value],
      actions: [
        :type, :stage_id, :status, :lost_reason, :field, :value,
        :message, :ai_prompt, :url, :title, :due_in_days
      ]
    )
  end
end
