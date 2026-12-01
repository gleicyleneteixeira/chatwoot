# == Schema Information
#
# Table name: deals
#
#  id                  :bigint           not null, primary key
#  amount_in_cents     :bigint           default(0), not null
#  custom_attributes   :jsonb            not null
#  lost_at             :datetime
#  lost_reason         :string           default(""), not null
#  name                :string           default(""), not null
#  position            :integer          default(1), not null
#  priority_level      :integer          default(0), not null
#  status              :integer          default(0), not null
#  won_at              :datetime
#  created_at          :datetime         not null
#  updated_at          :datetime         not null
#  account_id          :bigint           not null
#  assignee_id         :bigint
#  contact_id          :bigint           not null
#  conversation_id     :bigint
#  creator_id          :bigint
#  pipeline_id         :bigint           not null
#  stage_id            :bigint           not null
#
# Indexes
#
#  index_deals_on_account_id_and_status  (account_id,status)
#  index_deals_on_conversation_id        (conversation_id)
#  index_deals_on_stage_id_and_position  (stage_id,position)
#
class Deal < ApplicationRecord
  belongs_to :account
  belongs_to :pipeline
  belongs_to :stage
  belongs_to :contact, touch: true
  belongs_to :conversation, optional: true
  belongs_to :creator, class_name: 'User', optional: true
  belongs_to :assignee, class_name: 'User', optional: true
  has_many :events, dependent: :destroy
  has_many :deal_notes, dependent: :destroy

  enum status: { open: 0, won: 1, lost: 2 }
  enum priority_level: { none: 0, low: 1, medium: 2, high: 3 }, _prefix: true

  validates :name, presence: true
  validates :contact, presence: true
  validates :stage, presence: true
  validates :amount_in_cents, numericality: { greater_than_or_equal_to: 0 }
  validate :stage_belongs_to_pipeline
  validate :records_belong_to_account

  before_validation :assign_pipeline_and_stage, :assign_contact_from_conversation
  before_validation :assign_position, on: :create
  before_save :track_status_change
  after_update_commit :record_history_event, if: :saved_change_to_stage_id_or_status?
  after_update_commit :trigger_stage_automation, if: :saved_change_to_stage_id?

  scope :ordered, -> { order(:position) }

  def next_event_planned
    events.planned.first
  end

  # Última troca de etapa (ou a criação, se nunca trocou). Calculado a
  # partir dos eventos já carregados para não gerar N+1 na listagem.
  def last_stage_change_at
    events.select { |event| event.kind == 'deal_stage_change' }.map(&:created_at).max || created_at
  end

  def mark_as_won!
    update!(status: :won)
  end

  def mark_as_lost!(lost_reason = '')
    update!(status: :lost, lost_reason: lost_reason)
  end

  private

  def assign_pipeline_and_stage
    self.pipeline = stage.pipeline if pipeline.blank? && stage.present?
    self.stage = pipeline.stages.ordered.first if stage.blank? && pipeline.present?
  end

  def assign_contact_from_conversation
    return if contact.present? || conversation.blank?

    self.contact = conversation.contact
  end

  def assign_position
    return if position_changed? || stage.blank?

    self.position = (stage.deals.maximum(:position) || 0) + 1
  end

  def stage_belongs_to_pipeline
    return if stage.blank? || pipeline.blank?
    return if stage.pipeline_id == pipeline.id

    errors.add(:stage, 'must belong to the pipeline')
  end

  def records_belong_to_account
    [contact, conversation, stage, pipeline].compact.each do |record|
      next if record.account_id == account_id

      errors.add(:base, 'all records must belong to the account')
      break
    end
  end

  def track_status_change
    return unless status_changed?

    self.won_at = won? ? Time.current : nil
    self.lost_at = lost? ? Time.current : nil
    self.lost_reason = '' if open? || won?
  end

  def saved_change_to_stage_id_or_status?
    saved_change_to_stage_id? || saved_change_to_status?
  end

  # A automação nunca pode quebrar a movimentação: o sender engole os erros
  # e retorna false, então aqui só disparamos.
  def trigger_stage_automation
    Kanban::StageAutomationSender.new(self).send_move_message
  end

  def record_history_event
    kind = if saved_change_to_status?
             { 'won' => 'deal_won', 'lost' => 'deal_lost', 'open' => 'deal_reopened' }[status]
           else
             'deal_stage_change'
           end
    from_stage_id = saved_change_to_stage_id&.first
    from_stage = from_stage_id && Stage.find_by(id: from_stage_id)
    title = if saved_change_to_status?
              I18n.t("deals.history.status_#{status}", default: "Deal #{status}")
            elsif from_stage
              I18n.t(
                'deals.history.stage_change_from_to',
                from: from_stage.name,
                to: stage.name,
                default: "Moved from #{from_stage.name} to #{stage.name}"
              )
            else
              I18n.t('deals.history.stage_change', stage: stage.name, default: "Moved to #{stage.name}")
            end
    events.create!(
      account: account,
      contact: contact,
      kind: kind,
      title: title
    )
  end
end
