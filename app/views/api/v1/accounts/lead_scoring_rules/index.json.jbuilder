json.payload do
  json.array! @lead_scoring_rules do |lead_scoring_rule|
    json.partial! 'api/v1/accounts/lead_scoring_rules/lead_scoring_rule', lead_scoring_rule: lead_scoring_rule
  end
end
