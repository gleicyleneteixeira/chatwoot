class Api::V1::ConversationFlowWebhooksController < ApplicationController
  skip_before_action :authenticate_user!, raise: false
  skip_before_action :set_current_user, raise: false

  # Gatilho "Receber Webhook": uma requisição de fora dispara o fluxo.
  # POST /api/v1/conversation_flows/:id/trigger
  # Header: X-Flow-Token: <token do fluxo> (ou ?token= na URL)
  # Corpo JSON: { "contact": { "name": "...", "phone": "...", "email": "..." },
  #               "message": "texto da mensagem", "inbox_id": 1 }
  # A caixa (inbox) é a do fluxo, ou a informada no corpo.
  def trigger
    flow = ConversationFlow.find_by(id: params[:id])
    return render json: { error: 'Fluxo não encontrado.' }, status: :not_found if flow.blank?
    return render json: { error: 'Fluxo inativo.' }, status: :unprocessable_entity unless flow.active?
    return render json: { error: 'Token inválido.' }, status: :unauthorized unless valid_token?(flow)

    inbox = flow.inbox || Inbox.find_by(id: params[:inbox_id], account_id: flow.account_id)
    return render json: { error: 'Escolha uma caixa no fluxo ou informe inbox_id.' }, status: :unprocessable_entity if inbox.blank?

    conversation = find_or_create_conversation(flow, inbox)
    create_incoming_message(conversation, params[:message].to_s) if params[:message].present?
    ConversationFlows::ExecutorService.new(flow, conversation).start
    render json: { ok: true, conversation_id: conversation.id }
  rescue StandardError => e
    Rails.logger.error("ConversationFlow webhook trigger failed: #{e.message}")
    render json: { error: 'Não foi possível disparar o fluxo.' }, status: :unprocessable_entity
  end

  private

  def valid_token?(flow)
    token = request.headers['X-Flow-Token'].presence || params[:token].presence
    return false if token.blank? || flow.webhook_token.blank?

    ActiveSupport::SecurityUtils.secure_compare(token, flow.webhook_token)
  end

  def find_or_create_conversation(flow, inbox)
    contact_params = params[:contact] || {}
    contact = find_or_create_contact(flow.account, contact_params)
    contact_inbox = ContactInboxBuilder.new(
      contact: contact, inbox: inbox, source_id: contact_source_id(contact)
    ).perform
    ConversationBuilder.new(
      params: ActionController::Parameters.new(inbox_id: inbox.id),
      contact_inbox: contact_inbox
    ).perform
  end

  def find_or_create_contact(account, contact_params)
    phone = contact_params[:phone].to_s.strip
    email = contact_params[:email].to_s.strip
    contact = account.contacts.find_by(phone_number: phone) if phone.present?
    contact ||= account.contacts.find_by(email: email) if email.present?
    return contact if contact.present?

    account.contacts.create!(
      name: contact_params[:name].presence || phone.presence || email.presence || 'Contato webhook',
      phone_number: phone.presence,
      email: email.presence
    )
  end

  def contact_source_id(contact)
    contact.phone_number.presence || contact.email.presence || "flow-webhook-#{contact.id}"
  end

  def create_incoming_message(conversation, content)
    Messages::MessageBuilder.new(
      nil, conversation, { content: content, private: false, message_type: :incoming }
    ).perform
  end
end
