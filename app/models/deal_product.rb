class DealProduct < ApplicationRecord
  belongs_to :deal
  belongs_to :product

  validates :quantity, numericality: { only_integer: true, greater_than: 0 }
  validates :unit_amount_cents, numericality: { only_integer: true, greater_than_or_equal_to: 0 }
  validates :product_id, uniqueness: { scope: :deal_id }
  validate :product_belongs_to_account

  before_validation :set_unit_amount, on: :create
  after_create_commit :sync_deal_amount
  after_destroy_commit :sync_deal_amount

  def line_total_cents
    quantity.to_i * unit_amount_cents.to_i
  end

  private

  def set_unit_amount
    # unit_amount_cents is never accepted from the client; always snapshot
    # the product price at link time so later price changes don't rewrite
    # the value of deals that are already closed or in progress.
    self.unit_amount_cents = product.amount.to_i if product.present?
  end

  def product_belongs_to_account
    return if product.blank? || deal.blank?
    return if product.account_id == deal.account_id

    errors.add(:product, 'must belong to the same account')
  end

  def sync_deal_amount
    return unless deal.value_mode == 'products_sum'

    deal.update(amount: deal.products_total_cents)
  rescue StandardError => e
    Rails.logger.error("[DealProduct] Failed to sync deal #{deal_id} amount: #{e.message}")
  end
end
