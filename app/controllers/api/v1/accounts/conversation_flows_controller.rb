class Api::V1::Accounts::ConversationFlowsController < Api::V1::Accounts::BaseController
  before_action :current_account
  before_action :fetch_flow, except: [:index, :create]
  before_action :check_authorization

  def index
    @flows = Current.account.conversation_flows.ordered.includes(:steps)
  end

  def show; end

  def create
    @flow = Current.account.conversation_flows.new(permitted_params)
    return render_could_not_create_error(@flow.errors.messages) unless @flow.save
  end

  def update
    @flow.update!(permitted_params)
  end

  def destroy
    @flow.destroy!
    head :ok
  end

  private

  def fetch_flow
    @flow = Current.account.conversation_flows.find(params[:id])
  end

  def permitted_params
    params.permit(
      :name, :trigger_type, :inbox_id, :active,
      steps_attributes: [
        :id, :block_type, :position, :_destroy,
        :next_step_id, :true_step_id, :false_step_id,
        { config: {} }
      ]
    )
  end
end
