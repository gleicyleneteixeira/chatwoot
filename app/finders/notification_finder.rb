class NotificationFinder
  attr_reader :current_user, :current_account, :params

  RESULTS_PER_PAGE = 15

  def initialize(current_user, current_account, params = {})
    @current_user = current_user
    @current_account = current_account
    @params = params
    set_up
  end

  def notifications
    @notifications.page(current_page).per(RESULTS_PER_PAGE).order(last_activity_at: sort_order)
  end

  def unread_count
    if type_included?('read')
      # If we're including read notifications, filter to unread
      @notifications.where(read_at: nil).count
    else
      # Already filtered to unread notifications, just count
      @notifications.count
    end
  end

  def count
    @notifications.count
  end

  private

  def set_up
    find_all_notifications
    filter_snoozed_notifications
    filter_read_notifications
    filter_last_message_incoming
  end

  def find_all_notifications
    @notifications = current_user.notifications.where(account_id: @current_account.id)
  end

  def filter_snoozed_notifications
    @notifications = @notifications.where(snoozed_until: nil) unless type_included?('snoozed')
  end

  def filter_read_notifications
    @notifications = @notifications.where(read_at: nil) unless type_included?('read')
  end

  # Na aba de notificações só fica o que ainda espera resposta: a última
  # mensagem real da conversa precisa ser de entrada (recebida). Se o agente já
  # respondeu, não há mais nada pendente ali e a notificação some da lista.
  # "Mensagem real" é entrada, saída ou template, sem nota privada e sem
  # mensagem de atividade (troca de responsável, de status etc.): uma atividade
  # não é resposta, então não pode esconder a notificação. Sem nenhuma mensagem
  # real ainda, a notificação continua visível.
  def filter_last_message_incoming
    real_message_types = [
      Message.message_types[:incoming],
      Message.message_types[:outgoing],
      Message.message_types[:template]
    ].join(', ')
    answered_message_types = [
      Message.message_types[:outgoing],
      Message.message_types[:template]
    ].join(', ')
    @notifications = @notifications.where(
      "NOT EXISTS (SELECT 1 FROM messages WHERE messages.conversation_id = notifications.primary_actor_id " \
      "AND messages.message_type IN (#{answered_message_types}) " \
      "AND messages.private = false " \
      "AND messages.id = (SELECT MAX(m2.id) FROM messages m2 WHERE m2.conversation_id = messages.conversation_id " \
      "AND m2.message_type IN (#{real_message_types}) AND m2.private = false))"
    )
  end

  def type_included?(type)
    (params[:includes] || []).include?(type)
  end

  def current_page
    params[:page] || 1
  end

  def sort_order
    params[:sort_order] || :desc
  end
end
