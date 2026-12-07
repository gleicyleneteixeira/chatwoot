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
  has_many :pipeline_automations, -> { order(:id) }, dependent: :destroy
  has_many :lead_scoring_rules, -> { order(:position, :id) }, dependent: :destroy

  accepts_nested_attributes_for :stages, reject_if: :all_blank, allow_destroy: true

  # Origem que o funil atende: nulo serve todas; 'inbound' ou 'outbound'
  # marca o funil daquela origem (negócio novo ali já nasce com a origem).
  SOURCES = %w[inbound outbound].freeze

  validates :name, presence: true, uniqueness: { scope: :account_id }
  validates :source, inclusion: { in: SOURCES }, allow_nil: true
  validates :score_hot_threshold, :score_warm_threshold, numericality: { only_integer: true, greater_than_or_equal_to: 0 }

  before_validation :assign_position, on: :create

  scope :ordered, -> { order(:position) }

  private

  def assign_position
    return if position_changed? || account.blank?

    self.position = (account.pipelines.maximum(:position) || 0) + 1
  end
end
