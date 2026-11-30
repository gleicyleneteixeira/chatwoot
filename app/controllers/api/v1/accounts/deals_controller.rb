class Api::V1::Accounts::DealsController < Api::V1::Accounts::BaseController
  before_action :current_account
  before_action :fetch_deal, except: [:index, :create]
  before_action :check_authorization
  before_action :resolve_conversation_id, only: [:create, :update]

  def index
    @deals = Current.account.deals.includes(:contact, :stage, :pipeline, :conversation, :creator, :assignee, :events)
    @deals = @deals.where(pipeline_id: params[:pipeline_id]) if params[:pipeline_id].present?
    @deals = @deals.where(stage_id: params[:stage_id]) if params[:stage_id].present?
    @deals = @deals.where(status: params[:status]) if params[:status].present?
    @deals = @deals.where(contact_id: params[:contact_id]) if params[:contact_id].present?
    @deals = @deals.where(conversation_id: params[:conversation_id]) if params[:conversation_id].present?
    @deals = @deals.where('deals.name ILIKE ?', "%#{params[:q]}%") if params[:q].present?
    @deals = @deals.order(:stage_id, :position)
  end

  def show; end

  def create
    @deal = Current.account.deals.new(permitted_params)
    @deal.creator = Current.user if Current.user.is_a?(User)
    @deal.save!
  end

  def update
    @deal.update!(permitted_params)
  end

  def mark_as_won
    @deal.mark_as_won!
  end

  def mark_as_lost
    @deal.mark_as_lost!(params[:lost_reason].to_s)
  end

  def destroy
    @deal.destroy!
    head :ok
  end

  private

  def fetch_deal
    @deal = Current.account.deals.find(params[:id])
  end

  # A tela manda o número da conversa que aparece na URL (display_id), e não
  # o id interno. O negócio guarda o id interno, então traduz aqui dentro da
  # conta antes de salvar. Sem isso, o id 680 da URL apontava para outra
  # conversa (de outra conta) e a validação recusava o negócio com 422.
  def resolve_conversation_id
    deal_params = params[:deal]
    return unless deal_params.is_a?(ActionController::Parameters)

    value = deal_params[:conversation_id]
    return if value.blank?

    conversation = Current.account.conversations.find_by(display_id: value)
    if conversation
      deal_params[:conversation_id] = conversation.id
    else
      render json: { message: 'Conversation not found' }, status: :unprocessable_entity
    end
  end

  def permitted_params
    params.require(:deal).permit(
      :name, :status, :priority_level, :position, :amount_in_cents,
      :lost_reason, :stage_id, :pipeline_id, :contact_id,
      :conversation_id, :assignee_id, custom_attributes: {}
    )
  end
end
