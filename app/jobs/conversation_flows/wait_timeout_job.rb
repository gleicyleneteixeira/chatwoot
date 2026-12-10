module ConversationFlows
  # Dispara quando o tempo de espera pela resposta do cliente acaba.
  # O executor confere se o run ainda está esperando aquele mesmo
  # bloco — se a resposta já chegou, o job não faz nada.
  class WaitTimeoutJob < ApplicationJob
    queue_as :default

    def perform(run_id, step_id)
      run = ConversationFlowRun.find_by(id: run_id)
      return if run.blank?

      ExecutorService.new(run.conversation_flow, run.conversation, run: run).handle_timeout(step_id)
    end
  end
end
