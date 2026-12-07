# == Schema Information
#
# Table name: lead_scoring_rules
#
#  id          :bigint           not null, primary key
#  name        :string           default(""), not null
#  enabled     :boolean          default(TRUE), not null
#  condition   :jsonb            not null
#  points      :integer          default(0), not null
#  position    :integer          default(1), not null
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  account_id  :bigint           not null
#  pipeline_id :bigint           not null
#
# Indexes
#
#  index_lead_scoring_rules_on_account_id   (account_id)
#  index_lead_scoring_rules_on_pipeline_id  (pipeline_id)
#  index_lead_scoring_rules_on_pipeline_id_and_position  (pipeline_id,position)
#
class LeadScoringRule < ApplicationRecord
  belongs_to :account
  belongs_to :pipeline

  validates :points, numericality: { only_integer: true }
  validate :condition_must_be_valid

  scope :ordered, -> { order(:position, :id) }
  scope :enabled, -> { where(enabled: true) }

  private

  def condition_must_be_valid
    return if condition.blank?

    field = condition['field'] || condition[:field]
    operator = condition['operator'] || condition[:operator]
    return if Kanban::DealConditionMatcher::CONDITION_FIELDS.include?(field.to_s) &&
              Kanban::DealConditionMatcher::OPERATORS.include?(operator.to_s)

    errors.add(:condition, 'is invalid')
  end
end
