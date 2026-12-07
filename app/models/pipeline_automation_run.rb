# == Schema Information
#
# Table name: pipeline_automation_runs
#
#  id                     :bigint           not null, primary key
#  dedup_key              :string           default(""), not null
#  created_at             :datetime         not null
#  updated_at             :datetime         not null
#  pipeline_automation_id :bigint           not null
#  deal_id                :bigint           not null
#
# Indexes
#
#  index_pipeline_automation_runs_on_pipeline_automation_id  (pipeline_automation_id)
#  index_pipeline_automation_runs_on_deal_id                 (deal_id)
#  index_automation_runs_on_rule_deal_key  (pipeline_automation_id,deal_id,dedup_key) UNIQUE
#
class PipelineAutomationRun < ApplicationRecord
  belongs_to :pipeline_automation
  belongs_to :deal

  validates :dedup_key, presence: true
  validates :dedup_key, uniqueness: { scope: %i[pipeline_automation_id deal_id] }
end
