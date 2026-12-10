# == Schema Information
#
# Table name: channel_api
#
# O Whatsapp Lite reaproveita a tabela do Channel::Api (identifier, secret e
# webhook_url são os mesmos; a URL e a chave do WAHA ficam em
# additional_attributes). É uma subclasse só para o tipo de caixa aparecer
# separado do canal oficial e do canal API genérico — o fluxo de mensagens
# passa pelo WAHA (motor NOWEB/Baileys), nunca pelo Channel::Whatsapp.
#
class Channel::WhatsappLite < Channel::Api
  self.table_name = 'channel_api'

  # Sem isso o polimorfismo grava a caixa como Channel::Api, porque o
  # polymorphic_name padrão da subclasse STI é a classe base. Com isso
  # as caixas Lite novas passam a gravar Channel::WhatsappLite no inbox.
  def self.polymorphic_name
    'Channel::WhatsappLite'
  end

  def name
    'Whatsapp Lite'
  end
end
