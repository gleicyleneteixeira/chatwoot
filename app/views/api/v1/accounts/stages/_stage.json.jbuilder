json.id stage.id
json.name stage.name
json.position stage.position
json.pipeline_id stage.pipeline_id
json.created_at stage.created_at
json.updated_at stage.updated_at
json.total_amount_in_cents stage.total_amount_deals('all')
json.total_deals stage.total_quantity_deals('all')
json.open_deals stage.total_quantity_deals('open')
automation = stage.stage_automation
if automation.present?
  json.stage_automation do
    json.id automation.id
    json.move_enabled automation.move_enabled
    json.move_message automation.move_message
    json.reminder_enabled automation.reminder_enabled
    json.reminder_interval_value automation.reminder_interval_value
    json.reminder_interval_unit automation.reminder_interval_unit
    json.reminder_message automation.reminder_message
  end
else
  json.stage_automation nil
end
