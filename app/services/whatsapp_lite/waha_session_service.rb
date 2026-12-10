# Creates (or reuses) the WAHA session for a Whatsapp Lite inbox, with the
# Chatwoot webhook already configured so WAHA delivers message, ack and
# session.status events. Never raises: any failure returns :failed and is
# logged, so inbox creation is never blocked by WAHA being down.
class WhatsappLite::WahaSessionService
  SESSIONS_PATH = '/api/sessions'
  TIMEOUT_SECONDS = 5

  def initialize(inbox)
    @inbox = inbox
    @channel = inbox.channel
  end

  def call
    return :skipped if waha_url.blank? || waha_api_key.blank?

    return :exists if session_exists?

    response = post(SESSIONS_PATH, session_payload)
    response.is_a?(Net::HTTPSuccess) ? :created : :failed
  rescue StandardError => e
    Rails.logger.warn("[WhatsappLite] WAHA session creation failed for inbox #{@inbox.id}: #{e.class}: #{e.message}")
    :failed
  end

  private

  def session_exists?
    response = get("#{SESSIONS_PATH}/#{session_name}")
    response.is_a?(Net::HTTPSuccess)
  rescue StandardError
    false
  end

  def session_payload
    payload = { name: session_name, config: {} }
    payload[:config][:webhooks] = [{ url: webhook_url, events: %w[message message.ack session.status] }] if webhook_url.present?
    payload
  end

  # WAHA session name: the channel identifier (same value the webhook route
  # uses to find the inbox back).
  def session_name
    @channel.identifier.to_s
  end

  # Same public base URL the app already uses for other public webhooks
  # (Inbox#callback_webhook_url, e.g. /webhooks/whatsapp/:phone_number).
  # Never hardcode the install domain here.
  def webhook_url
    base_url = ENV.fetch('FRONTEND_URL', nil).to_s.delete_suffix('/')
    return if base_url.blank?

    "#{base_url}/webhooks/whatsapp_lite/#{@channel.identifier}"
  end

  def waha_url
    additional_attributes['waha_url'].to_s.strip.delete_suffix('/').presence ||
      ENV.fetch('WHATSAPP_LITE_WAHA_URL', nil).to_s.strip.delete_suffix('/')
  end

  def waha_api_key
    additional_attributes['waha_api_key'].to_s.strip.presence || ENV.fetch('WHATSAPP_LITE_WAHA_API_KEY', nil).to_s.strip
  end

  def additional_attributes
    @channel.additional_attributes.to_h
  end

  def http_for(uri)
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme == 'https'
    http.open_timeout = TIMEOUT_SECONDS
    http.read_timeout = TIMEOUT_SECONDS
    http
  end

  def headers
    { 'X-Api-Key' => waha_api_key }
  end

  def get(path)
    return nil if waha_url.blank? || waha_api_key.blank?

    uri = URI.parse("#{waha_url}#{path}")
    http_for(uri).request(Net::HTTP::Get.new(uri.request_uri, headers))
  end

  def post(path, body)
    return nil if waha_url.blank? || waha_api_key.blank?

    uri = URI.parse("#{waha_url}#{path}")
    request = Net::HTTP::Post.new(
      uri.request_uri,
      headers.merge('Content-Type' => 'application/json')
    )
    request.body = body.to_json
    http_for(uri).request(request)
  end
end
