# Registers a TikTok Lite inbox on the robot bridge so the user does not have
# to copy identifier/secret into the bridge stack by hand.
# Never raises: any failure returns :failed and is logged, so inbox creation
# is never blocked by the bridge being down.
class TiktokLite::BridgeRegistrationService
  REGISTRATION_PATH = '/register-inbox'
  TIMEOUT_SECONDS = 5

  def initialize(inbox)
    @inbox = inbox
    @channel = inbox.channel
  end

  def call
    return :skipped if bridge_token.blank?
    return :skipped if bridge_url.blank?

    response = post_registration
    response.is_a?(Net::HTTPSuccess) ? :registered : :failed
  rescue StandardError => e
    Rails.logger.warn("[TiktokLite] Bridge registration failed for inbox #{@inbox.id}: #{e.class}: #{e.message}")
    :failed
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

  def post_registration
    uri = URI.parse("#{bridge_url}#{REGISTRATION_PATH}")
    http = Net::HTTP.new(uri.host, uri.port)
    http.use_ssl = uri.scheme == 'https'
    http.open_timeout = TIMEOUT_SECONDS
    http.read_timeout = TIMEOUT_SECONDS
    request = Net::HTTP::Post.new(
      uri.request_uri,
      'Content-Type' => 'application/json',
      'Authorization' => "Bearer #{bridge_token}"
    )
    request.body = {
      identifier: @channel.identifier,
      secret: @channel.secret,
      webhook_url: @channel.webhook_url,
      inbox_name: @inbox.name
    }.to_json
    http.request(request)
  end
end
