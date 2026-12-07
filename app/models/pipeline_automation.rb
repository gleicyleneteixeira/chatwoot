# == Schema Information
#
# Table name: pipeline_automations
#
#  id             :bigint           not null, primary key
#  name           :string           default(""), not null
#  enabled        :boolean          default(TRUE), not null
#  trigger        :string           default(""), not null
#  trigger_config :jsonb            not null
#  conditions     :jsonb            not null
#  actions        :jsonb            not null
#  created_at     :datetime         not null
#  updated_at     :datetime         not null
#  account_id     :bigint           not null
#  pipeline_id    :bigint           not null
#
# Indexes
#
#  index_pipeline_automations_on_account_id      (account_id)
#  index_pipeline_automations_on_pipeline_id     (pipeline_id)
#  index_pipeline_automations_on_pipeline_id_and_enabled  (pipeline_id,enabled)
#
class PipelineAutomation < ApplicationRecord
  TRIGGERS = %w[
    deal_moved_to_stage
    task_overdue
    deal_created
    deal_status_changed
    deal_stalled
    field_changed
  ].freeze

  ACTION_TYPES = %w[
    move_to_stage
    change_status
    update_field
    send_message
    call_webhook
    create_task
    notify_assignee
  ].freeze

  belongs_to :account
  belongs_to :pipeline
  has_many :pipeline_automation_runs, dependent: :destroy

  validates :name, presence: true
  validates :trigger, presence: true, inclusion: { in: TRIGGERS }
  validate :actions_must_be_valid

  scope :ordered, -> { order(:id) }
  scope :enabled, -> { where(enabled: true) }

  private

  def actions_must_be_valid
    return if actions.blank?

    actions.each do |action|
      next if action.is_a?(Hash) && ACTION_TYPES.include?(action['type'] || action[:type])

      errors.add(:actions, 'contains an unknown action')
      break
    end
  end
end
