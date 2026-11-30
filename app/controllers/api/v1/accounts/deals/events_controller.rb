class Api::V1::Accounts::Deals::EventsController < Api::V1::Accounts::BaseController
  before_action :current_account
  before_action :fetch_deal
  before_action :fetch_event, except: [:index, :create]
  before_action :check_authorization

  def index
    @events = @deal.events.order(scheduled_at: :asc, created_at: :desc)
    @events = @events.where(kind: params[:kind]) if params[:kind].present?
    @events = @events.to_do if params[:pending] == 'true'
  end

  def show; end

  def create
    @event = @deal.events.new(permitted_params)
    @event.account = Current.account
    @event.contact = @deal.contact if @event.contact.blank?
    @event.save!
  end

  def update
    @event.update!(permitted_params)
  end

  def destroy
    @event.destroy!
    head :ok
  end

  private

  def fetch_deal
    @deal = Current.account.deals.find(params[:deal_id])
  end

  def fetch_event
    @event = @deal.events.find(params[:id])
  end

  def permitted_params
    params.require(:event).permit(
      :kind, :title, :content, :scheduled_at, :done_at,
      :auto_done, :status, :contact_id, :done, :schedule_type,
      :message_content
    )
  end
end
