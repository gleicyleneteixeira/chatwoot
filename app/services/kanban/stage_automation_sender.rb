module Kanban
  # Envia as mensagens das automações de etapa pela criação normal de
  # mensagem de saída do Chatwoot (Messages::MessageBuilder, o mesmo caminho
  # das regras de automação) e registra cada envio no histórico do negócio.
  # Nunca levanta exceção: uma falha de envio não pode quebrar a
  # movimentação do card nem o job de lembretes.
  class StageAutomationSender
    def initialize(deal)
      @deal = deal
    end

    def send_move_message
      automation = @deal.stage&.stage_automation
      return false unless @deal.open? && automation&.move_enabled? && automation.move_message.present?
      return false if @deal.conversation.blank?

      send_message(automation.move_message, 'notification_move')
    end

    def send_reminder(automation)
      return false unless @deal.open? && automation.reminder_enabled? && automation.reminder_message.present?
      return false if @deal.conversation.blank?

      if send_message(automation.reminder_message, 'notification_reminder')
        StageReminderDelivery.create!(deal: @deal, stage: @deal.stage, sent_at: Time.current)
        true
      else
        false
      end
    end

    # Disparo em massa para a coluna inteira: a mesma mensagem para os
    # contatos de todos os negócios abertos da etapa. Quem envia é o
    # usuário que disparou (sender); sem ele, cai no responsável do negócio,
    # como nas outras automações.
    def send_bulk_message(message, sender: nil)
      return false unless @deal.open? && message.present?
      return false if @deal.conversation.blank?

      send_message(
        message, 'notification_bulk', sender: sender,
        title: I18n.t('deals.history.notification_bulk', stage: @deal.stage.name,
                      default: "Bulk message sent in #{@deal.stage.name}")
      )
    end

    # Envio de mensagem agendado numa tarefa do negócio (frente 7): a
    # mensagem já vem escrita na tarefa; ao enviar, a tarefa é marcada
    # como concluída e o envio fica no histórico do negócio.
    def send_task_message(event)
      return false unless @deal.open? && event.message? && event.message_content.present?
      return false if @deal.conversation.blank?

      if send_message(
        event.message_content, 'notification_task_message',
        title: I18n.t('deals.history.notification_task_message', task: event.title,
                      default: "Scheduled message sent: #{event.title}")
      )
        event.update!(done_at: Time.current)
        true
      else
        false
      end
    end

    # Mensagem de uma regra de automação do funil: o texto já vem pronto
    # (escrito na regra ou gerado pela IA do Hub); o título fica no
    # histórico do negócio.
    def send_automation_message(message, title:)
      return false unless @deal.open? && message.present?
      return false if @deal.conversation.blank?

      send_message(message, 'notification_automation', title: title)
    end

    private

    def send_message(template, kind, title: nil, sender: nil)
      rendered = StageMessageRenderer.render(template, @deal)
      return false if rendered.blank?

      Messages::MessageBuilder.new(
        sender || @deal.assignee, @deal.conversation,
        content: rendered,
        private: false,
        content_attributes: { kanban_stage_automation: true, notification_kind: kind }
      ).perform
      record_notification_event(kind, rendered, title: title)
      true
    rescue StandardError => e
      ChatwootExceptionTracker.new(e, account: @deal.account).capture_exception
      false
    end

    def record_notification_event(kind, rendered, title: nil)
      title ||= if kind == 'notification_move'
                  I18n.t('deals.history.notification_move', stage: @deal.stage.name,
                         default: "Notification sent on move to #{@deal.stage.name}")
                else
                  I18n.t('deals.history.notification_reminder', stage: @deal.stage.name,
                         default: "Reminder sent in #{@deal.stage.name}")
                end
      @deal.events.create!(
        account: @deal.account,
        contact: @deal.contact,
        kind: kind,
        title: title,
        content: rendered
      )
    end
  end
end
