# == Schema Information
#
# Table name: conversation_flow_runs
#
#  id                   :bigint           not null, primary key
#  status               :string           default("active"), not null
#  data                 :jsonb            not null
#  created_at           :datetime         not null
#  updated_at           :datetime         not null
#  account_id           :bigint           not null
#  conversation_flow_id :bigint           not null
#  conversation_id      :bigint           not null
#  current_step_id      :bigint
#
# Indexes
#
#  index_conversation_flow_runs_on_conversation_id_and_status  (conversation_id,status)
#
class ConversationFlowRun < ApplicationRecord
  belongs_to :account
  belongs_to :conversation_flow
  belongs_to :conversation
  belongs_to :current_step, class_name: 'ConversationFlowStep', optional: true

  STATUSES = %w[active waiting completed failed].freeze

  validates :status, inclusion: { in: STATUSES }

  scope :active, -> { where(status: %w[active waiting]) }
  scope :waiting, -> { where(status: 'waiting') }

  def waiting?
    status == 'waiting'
  end

  def finish!(new_status = 'completed')
    update!(status: new_status, current_step: nil)
  end
end
