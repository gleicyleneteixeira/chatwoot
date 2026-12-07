class Product < ApplicationRecord
  belongs_to :account
  has_many :deal_products, dependent: :restrict_with_error
  has_many :deals, through: :deal_products

  validates :name, presence: true
  validates :amount, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  scope :ordered, -> { order(name: :asc) }
  scope :active, -> { where(active: true) }

  def amount_in_reais
    amount.to_i / 100.0
  end
end
