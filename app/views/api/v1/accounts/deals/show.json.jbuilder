json.partial! 'api/v1/accounts/deals/deal', deal: @deal
json.events do
  json.array! @deal.events.order(scheduled_at: :asc, created_at: :desc) do |event|
    json.partial! 'api/v1/accounts/deals/events/event', event: event
  end
end
