# == Schema Information
#
# Table name: pipelines
#
#  id           :bigint           not null, primary key
#  card_display :jsonb            not null
#  name         :string           default(""), not null
#  position     :integer          default(1), not null
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#  account_id   :bigint           not null
#
# Indexes
#
#  index_pipelines_on_account_id           (account_id)
#  index_pipelines_on_account_id_and_name  (account_id,name) UNIQUE
#  index_pipelines_on_account_id_and_position  (account_id,position)
#
class Pipeline < ApplicationRecord
  belongs_to :account
  has_many :stages, -> { order(:position) }, dependent: :destroy
  has_many :deals, dependent: :destroy
  has_many :deal_custom_field_definitions, -> { order(:position) }, dependent: :destroy

  accepts_nested_attributes_for :stages, reject_if: :all_blank, allow_destroy: true

  validates :name, presence: true, uniqueness: { scope: :account_id }

  before_validation :assign_position, on: :create

  scope :ordered, -> { order(:position) }

  private

  def assign_position
    return if position_changed? || account.blank?

    self.position = (account.pipelines.maximum(:position) || 0) + 1
  end
end
