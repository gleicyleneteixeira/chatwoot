module Enterprise::Concerns::Conversation
  extend ActiveSupport::Concern

  included do
    belongs_to :sla_policy, optional: true
    has_one :applied_sla, dependent: :destroy_async
    has_many :sla_events, dependent: :destroy_async
    has_many :calls, dependent: :destroy_async
    has_many :captain_responses, class_name: 'Captain::AssistantResponse', dependent: :nullify, as: :documentable
    has_many :captain_faq_observations, class_name: 'Captain::FaqObservation', dependent: :delete_all
    scope :with_sla_applicable_contact, -> { left_joins(:contact).where(contacts: { blocked: [false, nil] }) }

    before_validation :validate_sla_policy, if: -> { sla_policy_id_changed? }
    around_save :ensure_applied_sla_is_created, if: -> { sla_policy_id_changed? }

    # A resolved conversation that opens again starts a new SLA episode:
    # the FRT/RT clock restarts from the reopen instead of staying
    # anchored on the original creation date.
    after_update_commit :reset_sla_cycle_on_reopen,
                        if: -> { saved_change_to_status? && open? && status_before_last_save == 'resolved' }
  end

  def sla_applicable?
    !contact&.blocked?
  end

  def reset_sla_cycle_on_reopen
    return if applied_sla.blank?

    # Non-bang on purpose: this runs inside the message-create callback
    # chain (reopen_conversation), and a failure here must never break
    # sending the message that reopened the conversation.
    return unless applied_sla.update(cycle_started_at: Time.current, sla_status: :active)

    # AppliedSla only dispatches a conversation update when sla_status
    # changed; push the fresh due dates to the frontend otherwise.
    dispatch_conversation_updated_event unless applied_sla.saved_change_to_sla_status?
  end

  private

  def validate_sla_policy
    # TODO: remove these validations once we figure out how to deal with these cases
    if sla_policy_id.nil? && changes[:sla_policy_id].first.present?
      errors.add(:sla_policy, 'cannot remove sla policy from conversation')
      return
    end

    unless sla_applicable?
      errors.add(:sla_policy, 'cannot be assigned to conversations with blocked contacts')
      return
    end

    if changes[:sla_policy_id].first.present?
      errors.add(:sla_policy, 'conversation already has a different sla')
      return
    end

    errors.add(:sla_policy, 'sla policy account mismatch') if sla_policy&.account_id != account_id
  end

  # handling inside a transaction to ensure applied sla record is also created
  def ensure_applied_sla_is_created
    ActiveRecord::Base.transaction do
      yield
      create_applied_sla(sla_policy_id: sla_policy_id) if applied_sla.blank?
    end
  rescue ActiveRecord::RecordInvalid
    raise ActiveRecord::Rollback
  end
end
