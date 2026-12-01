# == Schema Information
#
# Table name: deal_custom_field_definitions
#
#  id          :bigint           not null, primary key
#  field_type  :integer          default(0), not null
#  name        :string           default(""), not null
#  options     :jsonb            not null
#  position    :integer          default(1), not null
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  account_id  :bigint           not null
#  pipeline_id :bigint           not null
#
# Indexes
#
#  index_deal_custom_field_definitions_on_account_id           (account_id)
#  index_deal_custom_field_definitions_on_pipeline_id          (pipeline_id)
#  index_deal_custom_field_definitions_on_pipeline_id_and_name  (pipeline_id,name) UNIQUE
#  index_deal_custom_field_definitions_on_pipeline_id_and_position  (pipeline_id,position)
#
class DealCustomFieldDefinition < ApplicationRecord
  belongs_to :account
  belongs_to :pipeline

  enum field_type: { text: 0, number: 1, currency: 2, date: 3, select: 4 }, _suffix: true

  validates :name, presence: true, uniqueness: { scope: :pipeline_id }
  validates :options, presence: true, if: :select_field_type?
  validate :pipeline_belongs_to_account

  before_validation :assign_position, on: :create
  before_validation :assign_account

  scope :ordered, -> { order(:position) }

  private

  def assign_account
    self.account = pipeline.account if pipeline.present? && account.blank?
  end

  def assign_position
    return if position_changed? || pipeline.blank?

    self.position = (pipeline.deal_custom_field_definitions.maximum(:position) || 0) + 1
  end

  def pipeline_belongs_to_account
    return if pipeline.blank? || account.blank?
    return if pipeline.account_id == account_id

    errors.add(:pipeline, 'must belong to the same account')
  end
end
