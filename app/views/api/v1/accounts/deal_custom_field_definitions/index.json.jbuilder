json.payload do
  json.array! @definitions do |definition|
    json.partial! 'api/v1/accounts/deal_custom_field_definitions/deal_custom_field_definition', definition: definition
  end
end
