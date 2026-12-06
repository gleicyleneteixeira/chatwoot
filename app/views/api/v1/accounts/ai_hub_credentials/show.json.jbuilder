json.partial! 'api/v1/accounts/ai_hub_credentials/ai_hub_credential', credential: @credential
if @discovery
  json.discovery do
    json.discovered @discovery[:discovered]
    json.free @discovery[:free]
    json.error @discovery[:error]
  end
end
