# frozen_string_literal: true

class AddExpectedCloseAtToDeals < ActiveRecord::Migration[7.1]
  def change
    add_column :deals, :expected_close_at, :date
  end
end
