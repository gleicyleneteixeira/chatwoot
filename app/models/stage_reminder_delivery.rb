# == Schema Information
#
# Table name: stage_reminder_deliveries
#
#  id         :bigint           not null, primary key
#  sent_at    :datetime         not null
#  created_at :datetime         not null
#  updated_at :datetime         not null
#  deal_id    :bigint           not null
#  stage_id   :bigint           not null
#
# Indexes
#
#  index_stage_reminder_deliveries_on_deal_id               (deal_id)
#  index_stage_reminder_deliveries_on_deal_id_and_stage_id_and_sent_at  (deal_id,stage_id,sent_at)
#  index_stage_reminder_deliveries_on_stage_id              (stage_id)
#
class StageReminderDelivery < ApplicationRecord
  belongs_to :deal
  belongs_to :stage

  validates :sent_at, presence: true
end
