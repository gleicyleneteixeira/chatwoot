# Sends an agent reply from a Whatsapp Lite inbox through WAHA
# (/api/sendText, /api/sendImage, /api/sendVideo, /api/sendVoice,
# /api/sendFile, /api/sendSticker). Mirrors Tiktok::SendOnTiktokService for
# status handling: success marks the message delivered, failure marks it
# failed with the error. Never touches Channel::Whatsapp / Unoapi.
class WhatsappLite::SendOnWhatsappLiteService < Base::SendOnChannelService
  TIMEOUT_SECONDS = 15

  private

  def channel_class
    Channel::WhatsappLite
  end

  def perform_reply
    message_id = send_message
    message.update!(source_id: message_id) if message_id.present?
    Messages::StatusUpdateService.new(message, 'delivered').perform
  rescue StandardError => e
    Rails.logger.error "[WhatsappLite] Send failed for message #{message.id}: #{e.class}: #{e.message}"
    Messages::StatusUpdateService.new(message, 'failed', e.message).perform
  end

  def send_message
    if message.attachments.any?
      send_attachments
    else
      send_text(message.outgoing_content.presence || message.content.to_s)
    end
  end

  def send_attachments
    message_id = nil
    message.attachments.each_with_index do |attachment, index|
      caption = index.zero? ? message.outgoing_content.presence || message.content.to_s : nil
      message_id = send_attachment(attachment, caption)
    end
    message_id
  end

  def send_attachment(attachment, caption)
    file = { url: attachment.download_url }
    file[:filename] = attachment.file.filename.to_s if attachment.file.attached?
    body = { chatId: chat_id, session: session_name, file: file }
    body[:caption] = caption if caption.present?

    if sticker_message?
      send_via('/api/sendSticker', body)
    elsif attachment.image?
      send_via('/api/sendImage', body)
    elsif attachment.video?
      send_via('/api/sendVideo', body)
    elsif attachment.audio?
      send_via('/api/sendVoice', body.merge(convert: true))
    else
      send_via('/api/sendFile', body)
    end
  rescue StandardError => e
    # Sticker send is unconfirmed on some WAHA versions (missing :session
    # param reported in the wild): fall back to sending it as a webp image.
    raise unless sticker_message?

    Rails.logger.warn("[WhatsappLite] sendSticker failed for message #{message.id}, falling back to image: #{e.message}")
    send_via('/api/sendImage', { chatId: chat_id, session: session_name, file: file, caption: caption }.compact)
  end

  def sticker_message?
    message.content_type == 'sticker'
  end

  def send_text(text)
    send_via('/api/sendText', { chatId: chat_id, text: text, session: session_name })
  end

  # WAHA accepts the contact as "<phone>@c.us"; when the contact was created
  # from a LID (no real phone), the stored source_id ("...@lid") is used
  # as-is so the reply still reaches the same chat.
  def chat_id
    source_id = contact_inbox.source_id.to_s
    return source_id if source_id.include?('@')

    digits = contact.phone_number.to_s.gsub(/\D/, '').presence || source_id.gsub(/\D/, '')
    "#{digits}@c.us"
  end

  def session_name
    channel.identifier.to_s
  end

  def send_via(path, body)
    response = post(path, body)
    raise "WAHA request failed: HTTP #{response&.code}" unless response.is_a?(Net::HTTPSuccess)

    parsed = JSON.parse(response.body)
    parsed.is_a?(Hash) ? parsed['id'].presence || parsed.dig('key', 'id') : nil
  end

  def waha_url
    additional_attributes['waha_url'].to_s.strip.delete_suffix('/').presence ||
      ENV.fetch('WHATSAPP_LITE_WAHA_URL', nil).to_s.strip.delete_suffix('/')
  end

  def waha_api_key
    additional_attributes['waha_api_key'].to_s.strip.presence || ENV.fetch('WHATSAPP_LITE_WAHA_API_KEY', nil).to_s.strip
  end

  def additional_attributes
    channel.additional_attributes.to_h
  end

  def post(path, body)
    raise 'WAHA URL/key not configured for this inbox' if waha_url.blank? || waha_api_key.blank?

    uri = URI.parse("#{waha_url}#{path}")
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme == 'https'
    http.open_timeout = TIMEOUT_SECONDS
    http.read_timeout = TIMEOUT_SECONDS
    request = Net::HTTP::Post.new(
      uri.request_uri,
      'Content-Type' => 'application/json',
      'X-Api-Key' => waha_api_key
    )
    request.body = body.to_json
    http.request(request)
  end
end
