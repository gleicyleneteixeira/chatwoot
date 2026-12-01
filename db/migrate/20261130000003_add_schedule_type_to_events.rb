# frozen_string_literal: true

class AddScheduleTypeToEvents < ActiveRecord::Migration[7.1]
  def change
    add_column :events, :schedule_type, :string, null: false, default: 'reminder'
    add_column :events, :message_content, :text
    add_index :events, %i[account_id schedule_type scheduled_at],
              name: 'index_events_on_account_schedule_type_scheduled_at'
  end
end
