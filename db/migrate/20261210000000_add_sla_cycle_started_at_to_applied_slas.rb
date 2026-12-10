# frozen_string_literal: true

class AddSlaCycleStartedAtToAppliedSlas < ActiveRecord::Migration[7.1]
  def change
    # Start of the current SLA episode. FRT/RT deadlines are anchored on
    # this instead of conversation.created_at, so when a resolved
    # conversation is reopened by a new message the clock restarts from
    # the reopen instead of showing the new message as instantly overdue.
    # NULL means "first episode": the model falls back to created_at.
    add_column :applied_slas, :cycle_started_at, :datetime
  end
end
