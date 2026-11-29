json.id pipeline.id
json.name pipeline.name
json.position pipeline.position
json.created_at pipeline.created_at
json.updated_at pipeline.updated_at
json.stages do
  json.array! pipeline.stages do |stage|
    json.partial! 'api/v1/accounts/stages/stage', stage: stage
  end
end
