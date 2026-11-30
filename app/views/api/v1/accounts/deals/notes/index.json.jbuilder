json.payload do
  json.array! @notes do |note|
    json.partial! 'api/v1/accounts/deals/notes/deal_note', note: note
  end
end
