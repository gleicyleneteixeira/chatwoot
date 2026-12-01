# == Schema Information
#
# Table name: stages
#
#  id          :bigint           not null, primary key
#  name        :string           default(""), not null
#  position    :integer          default(1), not null
#  created_at  :datetime         not null
#  updated_at  :datetime         not null
#  account_id  :bigint           not null
#  pipeline_id :bigint           not null
#
# Indexes
#
#  index_stages_on_account_id         (account_id)
#  index_stages_on_pipeline_id        (pipeline_id)
#  index_stages_on_pipeline_id_and_position  (pipeline_id,position)
#
class Stage < ApplicationRecord
  belongs_to :account
  belongs_to :pipeline
  has_many :deals, -> { order(:position) }, dependent: :destroy
  has_one :stage_automation, dependent: :destroy
  has_many :stage_reminder_deliveries, dependent: :destroy

  accepts_nested_attributes_for :stage_automation, update_only: true

  validates :name, presence: true
  validate :pipeline_belongs_to_account

  before_validation :assign_position, on: :create
  before_validation :assign_account

  scope :ordered, -> { order(:position) }

  def total_amount_deals(filter_status = 'all')
    query = deals
    query = query.where(status: filter_status) unless filter_status == 'all'
    query.sum(:amount_in_cents)
  end

  def total_quantity_deals(filter_status = 'all')
    return deals.count if filter_status == 'all'

    deals.where(status: filter_status).count
  end

  private

  def assign_account
    self.account = pipeline.account if pipeline.present? && account.blank?
  end

  def assign_position
    return if position_changed? || pipeline.blank?

    self.position = (pipeline.stages.maximum(:position) || 0) + 1
  end

  def pipeline_belongs_to_account
    return if pipeline.blank? || account.blank?
    return if pipeline.account_id == account_id

    errors.add(:pipeline, 'must belong to the same account')
  end
end
