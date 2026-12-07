module Kanban
  # Pontuação do lead: soma os pontos das regras de pontuação ativas do
  # funil cujas condições o negócio atende. Recalcula do zero (não
  # acumula), então mudar uma regra ou o negócio corrige o total.
  # Nunca levanta exceção nem dispara callbacks: grava com update_column.
  class LeadScorer
    def initialize(deal)
      @deal = deal
    end

    def recalculate!
      total = score
      return if total == @deal.score

      @deal.score = total
      @deal.update_column(:score, total)
      true
    rescue StandardError => e
      ChatwootExceptionTracker.new(e, account: @deal.account).capture_exception
      false
    end

    def score
      rules.sum { |rule| matches?(rule) ? rule.points.to_i : 0 }
    end

    private

    def rules
      @deal.pipeline&.lead_scoring_rules&.enabled&.to_a || []
    end

    def matches?(rule)
      condition = rule.condition
      return true if condition.blank?

      Kanban::DealConditionMatcher.matches?(@deal, condition)
    end
  end
end
