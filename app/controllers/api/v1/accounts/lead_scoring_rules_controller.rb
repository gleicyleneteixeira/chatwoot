class Api::V1::Accounts::LeadScoringRulesController < Api::V1::Accounts::BaseController
  before_action :current_account
  before_action :fetch_pipeline
  before_action :fetch_rule, except: [:index, :create]
  before_action :check_authorization

  def index
    @lead_scoring_rules = @pipeline.lead_scoring_rules.ordered
  end

  def show; end

  def create
    @lead_scoring_rule = @pipeline.lead_scoring_rules.new(permitted_params)
    @lead_scoring_rule.account = Current.account
    @lead_scoring_rule.save!
    rescore_pipeline_deals
  end

  def update
    @lead_scoring_rule.update!(permitted_params)
    rescore_pipeline_deals
  end

  def destroy
    @lead_scoring_rule.destroy!
    rescore_pipeline_deals
    head :ok
  end

  private

  # Mudar uma regra muda a pontuação de todos os negócios do funil.
  def rescore_pipeline_deals
    @pipeline.deals.open.find_each do |deal|
      Kanban::LeadScorer.new(deal).recalculate!
    end
  end

  def fetch_pipeline
    @pipeline = Current.account.pipelines.find(params[:pipeline_id])
  end

  def fetch_rule
    @lead_scoring_rule = @pipeline.lead_scoring_rules.find(params[:id])
  end

  def permitted_params
    params.require(:lead_scoring_rule).permit(
      :name, :enabled, :points, :position, condition: [:field, :operator, :value]
    )
  end
end
