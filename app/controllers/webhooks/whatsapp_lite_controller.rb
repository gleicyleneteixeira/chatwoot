# Receives WAHA webhooks for Whatsapp Lite inboxes. The inbox is found by
# the channel identifier in the URL (the same identifier used as the WAHA
# session name). Never raises on a bad payload: it logs and returns 200 so
# WAHA does not retry a payload we cannot process.
class Webhooks::WhatsappLiteController < ActionController::API
  def process_payload
    inbox = find_inbox
    return head :not_found if inbox.blank?

    return head :unauthorized unless valid_signature?(inbox)

    WhatsappLite::WebhookService.new(inbox: inbox, event: parsed_event).perform
    head :ok
  rescue StandardError => e
    Rails.logger.error("[WhatsappLite] Webhook error: #{e.class}: #{e.message}")
    head :ok
  end

  private

  def find_inbox
    channel = Channel::WhatsappLite.find_by(identifier: params[:identifier].to_s)
    channel&.inbox
  end

  def parsed_event
    JSON.parse(request_payload)
  rescue JSON::ParserError
    {}
  end

  def request_payload
    @request_payload ||= request.body.read
  end

  def webhook_secret(inbox)
    inbox.channel.additional_attributes.to_h['waha_webhook_secret'].to_s.strip.presence ||
      ENV.fetch('WHATSAPP_LITE_WAHA_WEBHOOK_SECRET', nil).to_s.strip
  end

  # When no secret is configured the webhook is accepted (WAHA signs only
  # when WHATSAPP_HOOK_HMAC_KEY is set); this is logged so a missing secret
  # in production is visible instead of silent.
  def valid_signature?(inbox)
    secret = webhook_secret(inbox)
    if secret.blank?
      Rails.logger.warn("[WhatsappLite] Accepting unsigned webhook for inbox #{inbox.id}: no waha_webhook_secret configured")
      return true
    end

    signature = request.headers['X-WAHA-Signature'].to_s
    return false if signature.blank?

    computed = OpenSSL::HMAC.hexdigest('SHA256', secret, request_payload)
    ActiveSupport::SecurityUtils.secure_compare(computed, signature)
  end
end
