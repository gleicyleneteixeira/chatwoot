json.id pipeline.id
json.name pipeline.name
json.position pipeline.position
json.source pipeline.source
json.score_hot_threshold pipeline.score_hot_threshold
json.score_warm_threshold pipeline.score_warm_threshold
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
json.pipeline_automations do
  json.array! pipeline.pipeline_automations do |automation|
    json.partial! 'api/v1/accounts/pipeline_automations/pipeline_automation',
                  pipeline_automation: automation
  end
end
json.lead_scoring_rules do
  json.array! pipeline.lead_scoring_rules do |rule|
    json.partial! 'api/v1/accounts/lead_scoring_rules/lead_scoring_rule',
                  lead_scoring_rule: rule
  end
end
