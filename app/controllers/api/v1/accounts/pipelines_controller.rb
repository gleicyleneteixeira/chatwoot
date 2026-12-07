class Api::V1::Accounts::PipelinesController < Api::V1::Accounts::BaseController
  before_action :current_account
  before_action :fetch_pipeline, except: [:index, :create]
  before_action :check_authorization

  def index
    @pipelines = Current.account.pipelines.ordered.includes(
      { stages: :stage_automation }, :deal_custom_field_definitions,
      :pipeline_automations, :lead_scoring_rules
    )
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

  # Funil de repescagem: cria o funil com as etapas prontas para recuperar
  # negócios perdidos ou frios. Não cria nada sozinho — só quando a usuária
  # clica no botão. A regra que leva os parados para cá é sugerida na tela
  # depois da criação (automação do funil de origem).
  def create_recapture
    if Current.account.pipelines.exists?(name: 'Repescagem')
      return render json: { message: 'Já existe um funil de repescagem.' },
                    status: :unprocessable_entity
    end

    @pipeline = Current.account.pipelines.create!(
      name: 'Repescagem',
      stages_attributes: [
        { name: 'A recuperar', position: 1 },
        { name: 'Contato retomado', position: 2 },
        { name: 'Reativado', position: 3 },
        { name: 'Perdido de novo', position: 4 }
      ]
    )
  end

  private

  def fetch_pipeline
    @pipeline = Current.account.pipelines.find(params[:id])
  end

  def permitted_params
    params.require(:pipeline).permit(
      :name, :position, :source, :score_hot_threshold, :score_warm_threshold,
      card_display: {},
      stages_attributes: [:id, :name, :position, :_destroy]
    )
  end
end
