# frozen_string_literal: true

class AiHub::ModelPolicy < ApplicationPolicy
  def index?
    @account_user.administrator?
  end

  def update?
    @account_user.administrator?
  end
end
