# == Schema Information
#
# Table name: stage_automations
#
#  id                      :bigint           not null, primary key
#  move_enabled            :boolean          default(FALSE), not null
#  move_message            :text             default(""), not null
#  reminder_enabled        :boolean          default(FALSE), not null
#  reminder_interval_unit  :string
#  reminder_interval_value :integer
#  reminder_message        :text             default(""), not null
#  created_at              :datetime         not null
#  updated_at              :datetime         not null
#  account_id              :bigint           not null
#  stage_id                :bigint           not null
#
# Indexes
#
#  index_stage_automations_on_account_id  (account_id)
#  index_stage_automations_on_stage_id    (stage_id) UNIQUE
#
class StageAutomation < ApplicationRecord
  belongs_to :account
  belongs_to :stage

  validates :stage_id, uniqueness: true
  validates :reminder_interval_value, numericality: { only_integer: true, greater_than: 0 }, if: :reminder_enabled?
  validates :reminder_interval_unit, inclusion: { in: %w[hours days] }, if: :reminder_enabled?
  validate :stage_belongs_to_account

  before_validation :assign_account

  def interval_in_seconds
    return nil unless reminder_enabled? && reminder_interval_value.present?

    reminder_interval_unit == 'days' ? reminder_interval_value.days : reminder_interval_value.hours
  end

  private

  def assign_account
    self.account = stage.account if stage.present? && account.blank?
  end

  def stage_belongs_to_account
    return if stage.blank? || account.blank?
    return if stage.account_id == account_id

    errors.add(:stage, 'must belong to the same account')
  end
end
