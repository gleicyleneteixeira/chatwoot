module Kanban
  class StageMessageRenderer
    VARIABLE_PATTERN = /\{\{\s*([a-z0-9_.]+)\s*\}\}/i

    def self.render(template, deal)
      new(deal).render(template)
    end

    def initialize(deal)
      @deal = deal
    end

    # Variável sem valor vira texto vazio, sem quebrar o envio.
    def render(template)
      return '' if template.blank?

      template.gsub(VARIABLE_PATTERN) { values[Regexp.last_match(1).downcase] || '' }
    end

    private

    def values
      @values ||= build_values
    end

    def build_values
      stage = @deal.stage
      pipeline = @deal.pipeline
      map = {
        'contato.nome' => @deal.contact&.name.to_s,
        'negocio.titulo' => @deal.name.to_s,
        'negocio.valor' => format_amount(@deal.amount_in_cents),
        'etapa.nome' => stage&.name.to_s,
        'funil.nome' => pipeline&.name.to_s,
        'agente.nome' => @deal.assignee&.name.to_s
      }
      pipeline&.deal_custom_field_definitions&.each do |definition|
        key = "campo.#{definition.name.parameterize(separator: '_')}"
        map[key] = format_custom_value(definition, @deal.custom_attributes[definition.id.to_s])
      end
      map
    end

    def format_amount(amount_in_cents)
      ActiveSupport::NumberHelper.number_to_currency(
        amount_in_cents.to_i / 100.0,
        unit: 'R$', separator: ',', delimiter: '.', format: '%u %n'
      )
    end

    def format_custom_value(definition, value)
      return '' if value.blank?

      case definition.field_type
      when 'currency'
        ActiveSupport::NumberHelper.number_to_currency(
          value.to_f,
          unit: 'R$', separator: ',', delimiter: '.', format: '%u %n'
        )
      when 'date'
        Date.parse(value.to_s).strftime('%d/%m/%Y')
      else
        value.to_s
      end
    rescue ArgumentError, Date::Error
      value.to_s
    end
  end
end
