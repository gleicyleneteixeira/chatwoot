# == Schema Information
#
# Table name: channel_api
#
# O TikTok Lite reaproveita a tabela do Channel::Api (identifier, secret e
# webhook_url são os mesmos; a URL da ponte fica em additional_attributes).
# É uma subclasse só para o tipo de caixa aparecer separado do canal oficial
# e do canal API genérico — o fluxo de mensagens é idêntico ao da API.
#
class Channel::TiktokLite < Channel::Api
  self.table_name = 'channel_api'

  def name
    'Tiktok Lite'
  end
end
