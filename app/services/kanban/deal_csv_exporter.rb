require 'csv'

module Kanban
  # Gera o CSV de exportação dos negócios de um funil e o modelo de planilha
  # para importação. Separador `;` e BOM UTF-8 para o Excel em pt-BR abrir
  # direto, sem precisar importar como texto. Valores em reais, com vírgula
  # decimal, na mesma convenção dos campos de moeda do negócio.
  class DealCsvExporter
    STATUS_LABELS = { 'open' => 'Aberto', 'won' => 'Ganho', 'lost' => 'Perdido' }.freeze
    PRIORITY_LABELS = { 'none' => 'Sem prioridade', 'low' => 'Baixa', 'medium' => 'Média', 'high' => 'Alta' }.freeze

    def initialize(deals, custom_field_definitions = [])
      @deals = deals
      @custom_field_definitions = custom_field_definitions
    end

    def generate
      CSV.generate(col_sep: ';', write_headers: true, headers: headers) do |csv|
        @deals.each { |deal| csv << row_for(deal) }
      end.prepend("\uFEFF")
    end

    def self.template(pipeline)
      definitions = pipeline.deal_custom_field_definitions.ordered
      exporter = new([], definitions)
      CSV.generate(col_sep: ';', write_headers: true, headers: exporter.headers) do |csv|
        csv << exporter.example_row(pipeline)
      end.prepend("\uFEFF")
    end

    def headers
      [
        'Título', 'Etapa', 'Status', 'Valor (R$)', 'Prioridade', 'Responsável',
        'Contato', 'E-mail do contato', 'Telefone do contato', 'Conversa',
        *@custom_field_definitions.map(&:name),
        'Criado em', 'Ganho em', 'Perdido em'
      ]
    end

    def example_row(pipeline)
      [
        'Exemplo de negócio',
        pipeline.stages.ordered.first&.name,
        'Aberto',
        '100,00',
        'Média',
        '',
        'Maria Silva',
        'maria@exemplo.com',
        '+5511999999999',
        '',
        *@custom_field_definitions.map { |definition| example_custom_value(definition) },
        '', '', ''
      ]
    end

    private

    def row_for(deal)
      [
        deal.name,
        deal.stage&.name,
        STATUS_LABELS.fetch(deal.status, deal.status),
        format_amount(deal.amount_in_cents),
        PRIORITY_LABELS.fetch(deal.priority_level, deal.priority_level),
        deal.assignee&.name || deal.creator&.name,
        deal.contact&.name,
        deal.contact&.email,
        deal.contact&.phone_number,
        deal.conversation&.display_id,
        *custom_field_values(deal),
        format_datetime(deal.created_at),
        format_datetime(deal.won_at),
        format_datetime(deal.lost_at)
      ]
    end

    def custom_field_values(deal)
      @custom_field_definitions.map do |definition|
        value = deal.custom_attributes&.[](definition.id.to_s)
        next if value.blank?

        case definition.field_type
        when 'currency' then format_amount((value.to_f * 100).round)
        when 'date' then format_date(value)
        else value.to_s
        end
      end
    end

    def example_custom_value(definition)
      case definition.field_type
      when 'text' then 'Exemplo'
      when 'number' then '1'
      when 'currency' then '50,00'
      when 'date' then '01/01/2027'
      when 'select' then definition.options&.first.to_s
      else ''
      end
    end

    def format_amount(amount_in_cents)
      format('%.2f', (amount_in_cents || 0) / 100.0).tr('.', ',')
    end

    def format_datetime(value)
      value&.strftime('%d/%m/%Y %H:%M')
    end

    def format_date(value)
      Date.parse(value.to_s).strftime('%d/%m/%Y')
    rescue Date::Error, ArgumentError
      value.to_s
    end
  end
end
