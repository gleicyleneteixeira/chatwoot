json.id model.id
json.model_id model.model_id
json.display_name model.display_name
json.is_free model.is_free
json.context_window model.context_window
json.max_output_tokens model.max_output_tokens
json.enabled model.enabled
json.stale model.stale
json.discovered_at model.discovered_at
stat = @stats ? @stats[model.model_id] : model.stat
json.stat do
  json.calls stat&.calls || 0
  json.successes stat&.successes || 0
  json.failures stat&.failures || 0
  json.consecutive_failures stat&.consecutive_failures || 0
  json.last_error stat&.last_error
  json.last_error_at stat&.last_error_at
  json.last_success_at stat&.last_success_at
  json.total_prompt_tokens stat&.total_prompt_tokens || 0
  json.total_completion_tokens stat&.total_completion_tokens || 0
end
