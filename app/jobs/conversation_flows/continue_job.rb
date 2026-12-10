module ConversationFlows
  class ContinueJob < ApplicationJob
    queue_as :default

    def perform(run_id)
      run = ConversationFlowRun.find_by(id: run_id)
      return if run.blank?

      ExecutorService.new(run.conversation_flow, run.conversation, run: run).continue
    end
  end
end
