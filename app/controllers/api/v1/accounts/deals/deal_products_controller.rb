class Api::V1::Accounts::Deals::DealProductsController < Api::V1::Accounts::BaseController
  before_action :current_account
  before_action :fetch_deal
  before_action :fetch_deal_product, only: [:destroy]
  before_action :check_authorization

  def index
    @deal_products = @deal.deal_products.includes(:product)
  end

  def create
    @deal_product = @deal.deal_products.new(permitted_params)
    @deal_product.save!
    @deal = @deal.reload
  end

  def destroy
    @deal_product.destroy!
    @deal = @deal.reload
    render :create
  end

  private

  def fetch_deal
    @deal = Current.account.deals.find(params[:deal_id])
  end

  def fetch_deal_product
    @deal_product = @deal.deal_products.find(params[:id])
  end

  def permitted_params
    params.require(:deal_product).permit(:product_id, :quantity)
  end
end
