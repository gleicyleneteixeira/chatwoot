# Talks to the robot bridge login endpoints so the TikTok login QR code and
# the verification puzzle can be shown inside Chatwoot, without opening the
# bridge status page. Never raises: any failure returns nil/false and is
# logged, so a bridge outage never breaks the inbox settings page.
class TiktokLite::BridgeLoginService
  LOGIN_PATH = '/login'
  QR_PATH = '/login/qr'
  CODE_PATH = '/login/code'
  TAP_PATH = '/login/tap'
  SCREENSHOT_PATH = '/login/screenshot'
  TIMEOUT_SECONDS = 5

  def initialize(inbox)
    @inbox = inbox
    @channel = inbox.channel
  end

  def login_state
    response = get(LOGIN_PATH)
    return nil unless response.is_a?(Net::HTTPSuccess)

    JSON.parse(response.body)
  rescue StandardError => e
    log_failure('login state', e)
    nil
  end

  def request_qr
    response = post(QR_PATH, {})
    response.is_a?(Net::HTTPSuccess)
  rescue StandardError => e
    log_failure('QR request', e)
    false
  end

  # Devolve { ok: true } ou { ok: false, error: "mensagem da ponte" } para
  # o painel mostrar por que o código não foi aceito, em vez de só
  # sumir sem dizer nada.
  def submit_code(code)
    response = post(CODE_PATH, { code: code.to_s })
    return { ok: true } if response.is_a?(Net::HTTPSuccess)

    { ok: false, error: bridge_error_message(response) }
  rescue StandardError => e
    log_failure('code submit', e)
    { ok: false, error: e.message }
  end

  def submit_tap(x:, y:, x2:, y2:)
    response = post(TAP_PATH, { x: x, y: y, x2: x2, y2: y2 })
    response.is_a?(Net::HTTPSuccess)
  rescue StandardError => e
    log_failure('tap submit', e)
    false
  end

  def puzzle_screenshot
    response = get(SCREENSHOT_PATH)
    return nil unless response.is_a?(Net::HTTPSuccess)

    [response.body, response['Content-Type'] || 'image/jpeg']
  rescue StandardError => e
    log_failure('puzzle screenshot', e)
    nil
  end

  private

  def bridge_url
    additional_attributes['bridge_url'].to_s.strip.delete_suffix('/')
  end

  def bridge_token
    additional_attributes['bridge_status_token'].to_s.strip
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
    { 'Authorization' => "Bearer #{bridge_token}" }
  end

  def get(path)
    return nil if bridge_url.blank? || bridge_token.blank?

    uri = URI.parse("#{bridge_url}#{path}")
    http_for(uri).request(Net::HTTP::Get.new(uri.request_uri, headers))
  end

  def post(path, body)
    return nil if bridge_url.blank? || bridge_token.blank?

    uri = URI.parse("#{bridge_url}#{path}")
    request = Net::HTTP::Post.new(
      uri.request_uri,
      headers.merge('Content-Type' => 'application/json')
    )
    request.body = body.to_json
    http_for(uri).request(request)
  end

  def bridge_error_message(response)
    return 'ponte do TikTok sem resposta' if response.nil?

    body = JSON.parse(response.body.to_s) rescue {}
    error = body['error'].presence || body['message'].presence
    return error if error

    "ponte respondeu #{response.code}"
  end

  def log_failure(action, error)
    Rails.logger.warn("[TiktokLite] Bridge #{action} failed for inbox #{@inbox.id}: #{error.class}: #{error.message}")
  end
end
