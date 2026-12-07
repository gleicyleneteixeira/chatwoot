module Kanban
  # Avalia as condições de uma regra de automação ou de pontuação contra
  # um negócio. Condição: { field, operator, value }. Campos:
  # stage_id, status, priority_level, amount (em reais), assignee_id,
  # age_days (dias desde a criação), stalled_days (dias sem movimentação),
  # has_reply (o contato já respondeu na conversa?) e tasks_done_count
  # (tarefas concluídas do negócio). Operadores: eq, gt, gte, lt, lte.
  module DealConditionMatcher
    CONDITION_FIELDS = %w[
      stage_id status priority_level amount assignee_id age_days
      stalled_days has_reply tasks_done_count
    ].freeze

    OPERATORS = %w[eq gt gte lt lte].freeze

    def self.matches_all?(deal, conditions)
      Array(conditions).all? { |condition| matches?(deal, condition) }
    end

    def self.matches?(deal, condition)
      condition = condition.with_indifferent_access if condition.is_a?(Hash)
      return false unless condition.is_a?(Hash)

      field = condition[:field].to_s
      operator = condition[:operator].to_s
      return false unless CONDITION_FIELDS.include?(field) && OPERATORS.include?(operator)

      compare(field_value(deal, field), operator, condition[:value])
    end

    def self.field_value(deal, field)
      case field
      when 'stage_id' then deal.stage_id
      when 'status' then deal.status
      when 'priority_level' then deal.priority_level
      when 'amount' then (deal.amount_in_cents || 0) / 100.0
      when 'assignee_id' then deal.assignee_id
      when 'age_days' then ((Time.current - deal.created_at) / 1.day).floor
      when 'stalled_days' then stalled_days(deal)
      when 'has_reply' then contact_replied?(deal)
      when 'tasks_done_count' then deal.events.where(kind: 'activity').where.not(done_at: nil).count
      end
    end

    def self.stalled_days(deal)
      last_change = deal.last_stage_change_at || deal.created_at
      ((Time.current - last_change) / 1.day).floor
    end

    # Resposta do contato: mensagem recebida (incoming) na conversa do
    # negócio. Sem conversa, não há resposta.
    def self.contact_replied?(deal)
      conversation = deal.conversation
      return false if conversation.blank?

      conversation.messages.where(message_type: :incoming).exists?
    end

    def self.compare(actual, operator, expected)
      case operator
      when 'eq'
        values_equal?(actual, expected)
      when 'gt'
        numeric?(actual) && numeric?(expected) && actual.to_f > expected.to_f
      when 'gte'
        numeric?(actual) && numeric?(expected) && actual.to_f >= expected.to_f
      when 'lt'
        numeric?(actual) && numeric?(expected) && actual.to_f < expected.to_f
      when 'lte'
        numeric?(actual) && numeric?(expected) && actual.to_f <= expected.to_f
      else
        false
      end
    end

    # 'none' é o valor que a tela manda para "sem responsável".
    def self.values_equal?(actual, expected)
      return actual.nil? if expected.to_s == 'none'
      return ActiveModel::Type::Boolean.new.cast(expected) == actual if actual.is_a?(TrueClass) || actual.is_a?(FalseClass)

      actual.to_s == expected.to_s
    end

    def self.numeric?(value)
      return true if value.is_a?(Numeric)

      value.to_s.match?(/\A-?\d+(\.\d+)?\z/)
    end
  end
end
