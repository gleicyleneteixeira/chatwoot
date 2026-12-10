module ConversationFlows
  # Motor de execução do construtor de fluxos (parte 1).
  # Anda pelos blocos em ordem, envia mensagens na conversa, PAUSA
  # quando o fluxo espera uma resposta do cliente e só continua
  # quando a resposta chega — nunca segue sozinho. Um erro num bloco
  # nunca quebra a conversa: o run termina como 'failed' e a
  # conversa segue normal. Cada bloco de ação reutiliza o
  # endpoint/serviço que o Chatwoot já tem para aquela ação.
  class ExecutorService
    MAX_STEPS = 100
    MAX_TIMEOUT_REMINDERS = 1

    def initialize(flow, conversation, run: nil)
      @flow = flow
      @conversation = conversation
      @run = run
    end

    def start
      return if @conversation.blank? || @flow.blank?
      return if ConversationFlowRun.active.exists?(conversation_flow: @flow, conversation: @conversation)

      @run = ConversationFlowRun.create!(
        account: @conversation.account,
        conversation_flow: @flow,
        conversation: @conversation,
        status: 'active'
      )
      walk(@flow.first_step)
    end

    # Retoma um run parado em Aguardar Resposta / Capturar Input.
    def resume(reply_content)
      return unless @run&.waiting?

      waiting_step = @run.current_step
      @run.data['last_reply'] = reply_content.to_s
      if waiting_step&.block_type == 'capture_input'
        field = waiting_step.config['field'].presence || 'resposta'
        @run.data[field] = reply_content.to_s
      end
      @run.update!(status: 'active')
      walk(waiting_step&.next_after)
    end

    # Retoma um run parado num Delay (chamado pelo job agendado).
    def continue
      return unless @run&.waiting?

      @run.update!(status: 'active')
      walk(@run.current_step)
    end

    # O tempo de espera pela resposta acabou (chamado pelo job agendado).
    # O que acontece é configurável no bloco: mandar lembrete, encerrar
    # a conversa ou ir para outro bloco.
    def handle_timeout(step_id)
      return unless @run&.waiting?
      return unless @run.current_step_id == step_id

      step = @run.current_step
      case step.config['timeout_action'].to_s
      when 'reminder'
        if (@run.data['timeout_reminders_sent'] || 0) < MAX_TIMEOUT_REMINDERS
          send_flow_text(step.config['timeout_message'].presence || default_timeout_message)
          @run.data['timeout_reminders_sent'] = (@run.data['timeout_reminders_sent'] || 0) + 1
          @run.save!
          schedule_wait_timeout(step)
        else
          resolve_conversation
          finish_run
        end
      when 'go_to_step'
        target = @flow.steps.find_by(id: step.config['timeout_next_step_id'])
        if target.present?
          @run.update!(status: 'active')
          walk(target)
        else
          resolve_conversation
          finish_run
        end
      else # 'resolve' (padrão) ou qualquer outro valor
        resolve_conversation
        finish_run
      end
    end

    private

    def walk(step, depth = 0)
      return finish_run if step.blank?
      return finish_run('failed') if depth >= MAX_STEPS

      @run.update!(current_step: step)
      case step.block_type
      when 'start'
        walk(step.next_after, depth + 1)
      when 'send_text'
        send_flow_text(step.config['text'].to_s)
        walk(step.next_after, depth + 1)
      when 'send_file'
        send_file(step)
        walk(step.next_after, depth + 1)
      when 'condition'
        walk(step.next_after(condition_matches?(step)), depth + 1)
      when 'switch'
        walk(switch_target(step), depth + 1)
      when 'delay'
        schedule_delay(step)
      when 'change_status'
        change_status(step)
        walk(step.next_after, depth + 1)
      when 'add_labels'
        add_labels(step)
        walk(step.next_after, depth + 1)
      when 'remove_labels'
        remove_labels(step)
        walk(step.next_after, depth + 1)
      when 'assign_agent'
        assign_agent(step)
        walk(step.next_after, depth + 1)
      when 'unassign_agent'
        @conversation.update!(assignee_id: nil, assignee_agent_bot_id: nil)
        walk(step.next_after, depth + 1)
      when 'assign_team'
        @conversation.update!(team_id: step.config['team_id'])
        walk(step.next_after, depth + 1)
      when 'unassign_team'
        @conversation.update!(team_id: nil)
        walk(step.next_after, depth + 1)
      when 'resolve_conversation'
        resolve_conversation
        walk(step.next_after, depth + 1)
      when 'reopen_conversation'
        @conversation.update!(status: :open)
        walk(step.next_after, depth + 1)
      when 'snooze_conversation'
        snooze_conversation(step)
        walk(step.next_after, depth + 1)
      when 'send_private_note'
        send_private_note(step)
        walk(step.next_after, depth + 1)
      when 'send_webhook'
        send_webhook(step)
        walk(step.next_after, depth + 1)
      when 'ai_agent'
        run_ai_agent(step)
        walk(step.next_after, depth + 1)
      when 'wait_reply', 'capture_input'
        @run.update!(status: 'waiting', current_step: step)
        schedule_wait_timeout(step)
      else
        walk(step.next_after, depth + 1)
      end
    rescue StandardError => e
      Rails.logger.error("ConversationFlow #{@flow.id} failed at step #{step&.id}: #{e.message}")
      finish_run('failed')
    end

    def finish_run(status = 'completed')
      @run&.finish!(status)
    end

    def send_flow_text(text)
      text = interpolate(text.to_s)
      return if text.blank?

      params = {
        content: text, private: false,
        content_attributes: { conversation_flow_id: @flow.id }
      }
      Messages::MessageBuilder.new(nil, @conversation, params).perform
    end

    def send_file(step)
      blob = ActiveStorage::Blob.find_signed(step.config['blob_signed_id'].to_s) if step.config['blob_signed_id'].present?
      return if blob.blank?

      params = {
        content: step.config['caption'].presence, private: false,
        attachments: [blob], content_attributes: { conversation_flow_id: @flow.id }
      }
      Messages::MessageBuilder.new(nil, @conversation, params).perform
    end

    def condition_matches?(step)
      text_matches?(@run.data['last_reply'].to_s, step.config['operator'], step.config['value'])
    end

    def text_matches?(reply, operator, value)
      reply = reply.to_s.downcase
      value = value.to_s.downcase
      return false if value.blank?

      case operator.to_s
      when 'equals' then reply == value
      when 'not_contains' then !reply.include?(value)
      else reply.include?(value)
      end
    end

    # Switch simples: casos por texto exato ou contém, na ordem;
    # o primeiro caso que bate leva para o bloco dele. Nenhum caso
    # bate → segue para o próximo bloco da ordem.
    def switch_target(step)
      reply = @run.data['last_reply'].to_s
      Array(step.config['cases']).each do |flow_case|
        next unless text_matches?(reply, flow_case['operator'], flow_case['value'])

        target = @flow.steps.find_by(id: flow_case['next_step_id'])
        return target if target.present?
      end
      step.next_after
    end

    def schedule_delay(step)
      seconds = step.config['seconds'].to_i
      seconds = 0 if seconds.negative?
      next_step = step.next_after
      @run.update!(status: 'waiting', current_step: next_step)
      ConversationFlows::ContinueJob.set(wait: seconds.seconds).perform_later(@run.id)
    end

    # Tempo de espera pela resposta, configurável no bloco.
    # Sem tempo configurado, espera para sempre até a resposta chegar.
    def schedule_wait_timeout(step)
      minutes = step.config['timeout_minutes'].to_i
      return if minutes <= 0

      ConversationFlows::WaitTimeoutJob.set(wait: minutes.minutes).perform_later(@run.id, step.id)
    end

    def default_timeout_message
      'Ainda estou aqui! Posso ajudar em mais alguma coisa?'
    end

    def change_status(step)
      status = step.config['status'].to_s
      return unless Conversation.statuses.key?(status)

      @conversation.update!(status: status)
    end

    def resolve_conversation
      @conversation.update!(status: :resolved)
    end

    def snooze_conversation(step)
      hours = step.config['hours'].to_i
      hours = 24 if hours <= 0
      @conversation.update!(status: :snoozed, snoozed_until: hours.hours.from_now)
    end

    def add_labels(step)
      labels = Array(step.config['labels']).map(&:to_s).reject(&:blank?)
      @conversation.add_labels(labels) if labels.any?
    end

    def remove_labels(step)
      labels = Array(step.config['labels']).map(&:to_s).reject(&:blank?)
      return if labels.empty?

      @conversation.update!(label_list: @conversation.label_list - labels)
    end

    def assign_agent(step)
      return if step.config['agent_id'].blank?

      Conversations::AssignmentService.new(
        conversation: @conversation, assignee_id: step.config['agent_id']
      ).perform
    end

    def send_private_note(step)
      text = interpolate(step.config['text'].to_s)
      return if text.blank?

      params = {
        content: text, private: true,
        content_attributes: { conversation_flow_id: @flow.id }
      }
      Messages::MessageBuilder.new(nil, @conversation, params).perform
    end

    # Envio para fora: reutiliza o WebhookJob do Chatwoot (o mesmo
    # usado pelas automações), com o conteúdo da conversa e do contato.
    def send_webhook(step)
      url = step.config['url'].to_s.strip
      return if url.blank?

      payload = @conversation.webhook_data.merge(
        event: 'conversation_flow.webhook',
        flow_id: @flow.id,
        flow_name: @flow.name,
        contact: {
          name: @conversation.contact&.name,
          email: @conversation.contact&.email,
          phone_number: @conversation.contact&.phone_number
        },
        last_reply: @run.data['last_reply'],
        captured: @run.data.except('last_reply')
      )
      WebhookJob.perform_later(url, payload)
    end

    # Agente de IA: usa SEMPRE o Hub de IA do Chatwoot (AiHub::Router),
    # nunca chave direta de provedor. Sem chave configurada no Hub, o
    # bloco pula com aviso registrado e o fluxo segue — não quebra nada.
    def run_ai_agent(step)
      instruction = step.config['prompt'].to_s.strip
      return if instruction.blank?

      account = @conversation.account
      unless AiHub::Router.available?(account: account)
        Rails.logger.warn("ConversationFlow #{@flow.id}: Hub de IA sem chave — bloco Agente de IA pulado.")
        return
      end

      history = @conversation.messages.where(private: false).order(:created_at).last(10).map do |message|
        { role: message.incoming? ? 'user' : 'assistant', content: message.content.to_s }
      end
      messages = [
        { role: 'system', content: instruction },
        *history,
        { role: 'user', content: @run.data['last_reply'].to_s.presence || 'Responda ao cliente.' }
      ]
      result = AiHub::Router.chat(feature: 'conversation_flow', account: account, messages: messages)
      reply = result[:message].to_s.strip
      if reply.blank?
        Rails.logger.warn("ConversationFlow #{@flow.id}: Hub de IA sem resposta — bloco Agente de IA pulado.")
        return
      end

      send_flow_text(reply)
    end

    def interpolate(text)
      contact = @conversation.contact
      text
        .gsub('{{contato.nome}}', contact&.name.to_s)
        .gsub('{{agente.nome}}', @conversation.assignee&.name.to_s)
    end
  end
end
