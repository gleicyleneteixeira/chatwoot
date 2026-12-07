class CampaignMessageJob < ApplicationJob
  include Whatsapp::IncomingMessageServiceHelpers
  include FileTypeHelper
  queue_as :low
  retry_on ActiveRecord::RecordNotFound, wait: 30.seconds, attempts: 5

  # Sends one step of a campaign to one contact. Campaigns without a sequence
  # behave exactly as before (a single text message, optionally with the
  # campaign media). Campaigns with message_steps send one step per job run:
  # step 0 creates the conversation, each later step reuses it and is
  # scheduled after the configured interval between messages.
  def perform(account_id, inbox_id, campaign_id, content, audience, step_index = 0, conversation_id = nil)
    campaign = Campaign.find(campaign_id)
    inbox = Inbox.find(inbox_id)
    steps = campaign.sequence_steps
    step = steps[step_index] || { 'kind' => 'text', 'content' => content }

    conversation = nil
    begin
      conversation =
        if conversation_id.present?
          Conversation.find(conversation_id)
        else
          contact_inbox = create_contact_inbox(inbox_id, audience)
          create_conversation(contact_inbox)
        end
      send_step(campaign, inbox, conversation, step, content, audience, step_index)
    rescue StandardError => e
      Rails.logger.error("[Campaign #{campaign_id}] Failed to send step #{step_index + 1}: #{e.message}")
      # Keep the existing retry behaviour for missing records.
      raise if e.is_a?(ActiveRecord::RecordNotFound)
      # Without a conversation there is nowhere to send the remaining steps.
      return if conversation.nil?
    end

    schedule_next_step(campaign, account_id, inbox_id, audience, step_index, steps, conversation.id)
  end

  private

  def send_step(campaign, inbox, conversation, step, legacy_content, audience, step_index)
    kind = step['kind'] == 'image' ? 'image' : 'text'
    message_content = bind(step['content'].presence || legacy_content.to_s, audience)

    if kind == 'text' && unoapi_inbox?(inbox) && Groq::TextVariationService.enabled?(account: campaign.account)
      message_content = Groq::TextVariationService.new(text: message_content, account: campaign.account).perform
    end

    message = conversation.messages.new(
      content: message_content,
      account_id: campaign.account_id,
      content_type: :text,
      inbox_id: inbox.id,
      message_type: :outgoing,
      status: :progress,
      additional_attributes: {
        campaign_id: campaign.id,
        audience_id: audience[:audience_id],
        campaign_step: step_index + 1
      }
    )
    attach_step_media(message, campaign, step)
    message.save!
  end

  def unoapi_inbox?(inbox)
    inbox.channel_type == 'Channel::Whatsapp' && inbox.channel&.provider == 'unoapi'
  end

  # Legacy campaigns (no sequence): the single campaign media, as before.
  # Campaigns with a sequence: each image step carries its own media.
  def attach_step_media(message, campaign, step)
    if campaign.message_steps.blank?
      attach_campaign_media(message, campaign)
      return
    end
    return unless step['kind'] == 'image' && step['media_blob_signed_id'].present?

    blob = ActiveStorage::Blob.find_signed(step['media_blob_signed_id'])
    return if blob.blank?

    attachment = message.attachments.build(
      account_id: message.account_id,
      file_type: file_type(blob.content_type)
    )
    attachment.file.attach(blob)
  rescue StandardError => e
    Rails.logger.error("[Campaign #{campaign.id}] Failed to attach step media: #{e.message}")
  end

  def schedule_next_step(campaign, account_id, inbox_id, audience, step_index, steps, conversation_id)
    next_index = step_index + 1
    return if next_index >= steps.length

    next_step = steps[next_index]
    self.class.set(wait: campaign.step_interval_seconds.seconds).perform_later(
      account_id,
      inbox_id,
      campaign.id,
      next_step['content'].to_s,
      audience,
      next_index,
      conversation_id
    )
  end

  def bind(template, params)
    params[:first_name] = params[:name].split[0]&.capitalize if params[:name]
    [:identifier, :first_name, :name, :due_at, :value, :scheduled_at].reduce(template) do |content, field|
      params[field] ? content.gsub("##{field}", params[field]) : content
    end
  end

  def create_contact_inbox(inbox_id, params)
    phone_number = params[:phone_number].delete('+').to_s
    phone_number = brazil_phone_number?(phone_number) ? normalised_brazil_mobile_number(phone_number) : phone_number

    attributes = { name: params[:name], phone_number: "+#{phone_number}" }

    contact_inbox = ContactInboxWithContactBuilder.new(
      source_id: phone_number,
      inbox: Inbox.find(inbox_id),
      contact_attributes: attributes
    ).perform

    raise ActiveRecord::RecordNotFound if contact_inbox.nil?

    [:email, :identifier].each do |field|
      next if contact_inbox.contact[field] || !params[field]

      # rubocop:disable Rails/SkipsModelValidations
      begin
        contact_inbox.contact.update_column(field, params[field])
      rescue ActiveRecord::RecordNotUnique => e
        Rails.logger.warn("Ignore exception on campaign message job: #{e.message}")
      end
      # rubocop:enable Rails/SkipsModelValidations
    end

    contact_inbox
  end

  def create_conversation(contact_inbox)
    conversation = ConversationBuilder.new(params: { status: :resolved }, contact_inbox: contact_inbox).perform
    raise ActiveRecord::RecordNotFound if conversation.nil?

    conversation
  end

  def attach_campaign_media(message, campaign)
    return unless campaign.media&.attached?

    attachment = message.attachments.build(
      account_id: message.account_id,
      file_type: file_type(campaign.media.blob.content_type)
    )
    attachment.file.attach(campaign.media.blob)
  end
end
