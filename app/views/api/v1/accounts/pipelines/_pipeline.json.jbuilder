json.id pipeline.id
json.name pipeline.name
json.position pipeline.position
json.card_display pipeline.card_display
json.created_at pipeline.created_at
json.updated_at pipeline.updated_at
json.stages do
  json.array! pipeline.stages do |stage|
    json.partial! 'api/v1/accounts/stages/stage', stage: stage
  end
end
json.custom_field_definitions do
  json.array! pipeline.deal_custom_field_definitions do |definition|
    json.partial! 'api/v1/accounts/deal_custom_field_definitions/deal_custom_field_definition',
                  definition: definition
  end
end
