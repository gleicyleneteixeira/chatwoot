class Groq::TextVariationService
  FEATURE = 'campaign_variation'.freeze
  LEGACY_BASE_URL = 'https://api.groq.com/openai/v1'.freeze
  MAX_OUTPUT_TOKENS = 512

  # Prompt que era o default de ENV['GROQ_WHATSAPP_CAMPAIGN_PROMPT'] — agora
  # é uma constante no serviço; o texto não muda.
  PROMPT_TEMPLATE = <<~PROMPT
    Você é um assistente que reescreve mensagens de campanha de WhatsApp em português brasileiro.
    Reescreva o texto abaixo usando sinônimos e pequenas variações naturais,
    mantendo exatamente o mesmo significado, intenção comercial, números, URLs e emojis.
    Não traduza para outro idioma e não adicione ou remova links.
    Responda apenas com a mensagem reescrita, sem explicações adicionais.

    Texto: "{{text}}"
  PROMPT

  attr_reader :text, :account

  def self.enabled?(account:)
    AiHub::Router.available?(account: account) || ENV['GROQ_API_KEY'].present?
  end

  def initialize(text:, account:)
    @text = text
    @account = account
  end

  # Fail-open: qualquer erro devolve o texto original, como antes.
  def perform
    result = AiHub::Router.chat(
      feature: FEATURE, account: account,
      messages: [{ role: 'user', content: prompt }],
      max_output_tokens: MAX_OUTPUT_TOKENS,
      legacy: legacy_credential
    )

    if result[:error].present?
      Rails.logger.error "[GROQ] #{result[:error]}"
      return text
    end

    content = result[:message].to_s.strip
    content.present? ? content : text
  rescue StandardError => e
    Rails.logger.error "[GROQ] Exception: #{e.class} - #{e.message}"
    text
  end

  private

  def prompt
    PROMPT_TEMPLATE.gsub('{{text}}', text.to_s)
  end

  # Fallback legado: a chave antiga do ENV continua valendo quando o hub
  # não tem candidato (mesma base e mesmo modelo de antes).
  def legacy_credential
    key = ENV['GROQ_API_KEY'].presence
    return nil if key.blank?

    { api_key: key, api_base: LEGACY_BASE_URL, source: :groq_env }
  end
end
