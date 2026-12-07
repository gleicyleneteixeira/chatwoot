json.payload do
  json.array! @pipeline_automations do |pipeline_automation|
    json.partial! 'api/v1/accounts/pipeline_automations/pipeline_automation', pipeline_automation: pipeline_automation
  end
end
