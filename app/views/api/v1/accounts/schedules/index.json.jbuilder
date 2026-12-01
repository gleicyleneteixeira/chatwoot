json.deal_tasks do
  json.array! @deal_tasks do |event|
    json.partial! 'api/v1/accounts/schedules/deal_task', event: event
  end
end
json.conversation_messages @conversation_messages
