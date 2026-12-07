# frozen_string_literal: true

class AddCampaignSequenceFields < ActiveRecord::Migration[7.1]
  def change
    add_column :campaigns, :message_steps, :jsonb, default: [], null: false
    add_column :campaigns, :interval_between_messages_seconds, :integer
    add_column :campaigns, :interval_between_contacts_seconds, :integer
    add_column :campaigns, :randomize_sender, :boolean, default: false, null: false
    add_column :campaigns, :sender_inbox_ids, :jsonb, default: [], null: false
  end
end
