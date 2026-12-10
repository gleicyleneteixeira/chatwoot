# Talks to the WAHA session endpoints so the WhatsApp login QR code and the
# connection status can be shown inside Chatwoot, without opening the WAHA
# dashboard. Never raises: any failure returns nil/false and is logged, so a
# WAHA outage never breaks the inbox settings page.
#
# WAHA session.status values are mapped to the simple states the frontend
# needs: SCAN_QR_CODE -> 'qr', WORKING -> 'open', STOPPED/FAILED -> 'closed'.
class WhatsappLite::WahaLoginService
  TIMEOUT_SECONDS = 5

  STATUS_MAP = {
    'SCAN_QR_CODE' => 'qr',
    'WORKING' => 'open',
    'STOPPED' => 'closed',
    'FAILED' => 'closed'
  }.freeze

  def initialize(inbox)
    @inbox = inbox
    @channel = inbox.channel
  end

  # Returns a Hash with 'state' (qr/open/closed), 'status' (raw WAHA status),
  # 'phone', 'pushName' and 'qr_image' (base64, only while state is 'qr').
  def login_state
    session = fetch_session
    return nil unless session.is_a?(Hash)

    status = session['status'].to_s
    state = STATUS_MAP.fetch(status, 'closed')
    me = session['me'].is_a?(Hash) ? session['me'] : {}
    phone = phone_from_id(me['id'])
    {
      'state' => state,
      'status' => status,
      'phone' => phone,
      'pushName' => me['pushName'].presence,
      'qr_image' => state == 'qr' ? fetch_qr_image : nil
    }
  rescue StandardError => e
    log_failure('login state', e)
    nil
  end

  # Starts the session when it is stopped, then returns the QR code image as
  # a base64 string (or nil when WAHA has no QR to show, e.g. already open).
  def request_qr
    session = fetch_session
    status = session.is_a?(Hash) ? session['status'].to_s : nil
    post("/api/sessions/#{session_name}/start", {}) if %w[STOPPED FAILED].include?(status)
    fetch_qr_image
  rescue StandardError => e
    log_failure('QR request', e)
    nil
  end

  def logout
    response = post('/api/sessions/logout', { name: session_name })
    response.is_a?(Net::HTTPSuccess)
  rescue StandardError => e
    log_failure('logout', e)
    false
  end

  private

  def fetch_session
    response = get("/api/sessions/#{session_name}")
    return nil unless response.is_a?(Net::HTTPSuccess)

    JSON.parse(response.body)
  end

  def fetch_qr_image
    response = get("/api/#{session_name}/auth/qr", 'Accept' => 'application/json')
    return nil unless response.is_a?(Net::HTTPSuccess)

    parsed = JSON.parse(response.body)
    parsed.is_a?(Hash) ? parsed['qr'].presence || parsed['image'].presence : nil
  rescue StandardError
    nil
  end

  def phone_from_id(id)
    digits = id.to_s.sub(/@(c\.us|lid|s\.whatsapp\.net)\z/, '')
    digits.match?(/\A\d{7,15}\z/) ? digits : nil
  end

  def session_name
    @channel.identifier.to_s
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

  def headers(extra = {})
    { 'X-Api-Key' => waha_api_key }.merge(extra)
  end

  def get(path, extra_headers = {})
    return nil if waha_url.blank? || waha_api_key.blank?

    uri = URI.parse("#{waha_url}#{path}")
    http_for(uri).request(Net::HTTP::Get.new(uri.request_uri, headers(extra_headers)))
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

  def log_failure(action, error)
    Rails.logger.warn("[WhatsappLite] WAHA #{action} failed for inbox #{@inbox.id}: #{error.class}: #{error.message}")
  end
end
