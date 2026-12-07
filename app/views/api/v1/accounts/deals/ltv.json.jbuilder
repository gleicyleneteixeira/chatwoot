json.payload do
  json.array! @customer_ltv do |row|
    json.contact_id row[:contact_id]
    json.name row[:name]
    json.total_in_cents row[:total_in_cents]
    json.won_count row[:won_count]
  end
end
