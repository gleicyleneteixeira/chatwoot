json.array! @flows do |flow|
  json.partial! 'api/v1/accounts/conversation_flows/conversation_flow', flow: flow
end
