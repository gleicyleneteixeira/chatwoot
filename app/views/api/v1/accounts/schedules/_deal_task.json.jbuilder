json.partial! 'api/v1/accounts/deals/events/event', event: event
json.deal do
  json.id event.deal.id
  json.name event.deal.name
  json.status event.deal.status
  json.pipeline_id event.deal.pipeline_id
  json.stage_id event.deal.stage_id
  json.stage_name event.deal.stage&.name
  json.conversation do
    json.display_id event.deal.conversation&.display_id
  end
end
json.contact do
  json.id event.contact.id
  json.name event.contact.name
end
