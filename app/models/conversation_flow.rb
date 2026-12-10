# == Schema Information
#
# Table name: conversation_flows
#
#  id           :bigint           not null, primary key
#  name         :string           default(""), not null
#  trigger_type :string           default("conversation_created"), not null
#  active       :boolean          default(TRUE), not null
#  created_at   :datetime         not null
#  updated_at   :datetime         not null
#  account_id   :bigint           not null
#  inbox_id     :bigint
#
# Indexes
#
#  index_conversation_flows_on_account_id            (account_id)
#  index_conversation_flows_on_account_id_and_name   (account_id,name) UNIQUE
#  index_conversation_flows_on_inbox_id              (inbox_id)
#
class ConversationFlow < ApplicationRecord
  belongs_to :account
  belongs_to :inbox, optional: true
  has_many :steps, -> { order(:position) }, class_name: 'ConversationFlowStep', dependent: :destroy
  has_many :runs, dependent: :destroy

  # Parte 1: gatilho de conversa (criação / primeira mensagem) e
  # gatilho de webhook (requisição externa com o token do fluxo).
  # O gatilho de kanban chega na parte 2.
  TRIGGER_TYPES = %w[conversation_created webhook].freeze

  validates :name, presence: true, uniqueness: { scope: :account_id }
  validates :trigger_type, inclusion: { in: TRIGGER_TYPES }
  validates :webhook_token, uniqueness: true, allow_nil: true

  before_create :ensure_webhook_token

  accepts_nested_attributes_for :steps, reject_if: :all_blank, allow_destroy: true

  scope :active, -> { where(active: true) }
  scope :ordered, -> { order(:id) }

  def first_step
    steps.first
  end

  def applies_to?(conversation)
    return false unless active?
    return true if inbox_id.blank?

    conversation.inbox_id == inbox_id
  end

  private

  def ensure_webhook_token
    self.webhook_token ||= SecureRandom.hex(16)
  end
end
