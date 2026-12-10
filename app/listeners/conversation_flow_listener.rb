class ConversationFlowListener < BaseListener
  def conversation_created(event)
    conversation = event.data[:conversation]
    return if conversation.blank?

    start_flows_for(conversation)
  end

  def message_created(event)
    message = event.data[:message]
    return if message.blank?
    return unless message.incoming?
    return if message.private? || message.activity?
    return if message.content_attributes['conversation_flow_id'].present?

    conversation = message.conversation
    resume_waiting_run(conversation, message.content.to_s) ||
      start_flows_for(conversation)
  end

  private

  def start_flows_for(conversation)
    ConversationFlow.active.where(trigger_type: 'conversation_created').find_each do |flow|
      next unless flow.applies_to?(conversation)

      ConversationFlows::ExecutorService.new(flow, conversation).start
    rescue StandardError => e
      Rails.logger.error("ConversationFlow #{flow.id} could not start: #{e.message}")
    end
  end

  def resume_waiting_run(conversation, reply_content)
    run = ConversationFlowRun.waiting.where(conversation: conversation).order(:updated_at).first
    return false if run.blank?

    ConversationFlows::ExecutorService.new(run.conversation_flow, conversation, run: run).resume(reply_content)
    true
  end
end
