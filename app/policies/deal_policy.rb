class DealPolicy < ApplicationPolicy
  def index?
    @account_user.administrator? || @account_user.agent?
  end

  def show?
    @account_user.administrator? || @account_user.agent?
  end

  def create?
    @account_user.administrator? || @account_user.agent?
  end

  def update?
    @account_user.administrator? || @account_user.agent?
  end

  def mark_as_won?
    @account_user.administrator? || @account_user.agent?
  end

  def mark_as_lost?
    @account_user.administrator? || @account_user.agent?
  end

  def export?
    @account_user.administrator? || @account_user.agent?
  end

  def import_template?
    @account_user.administrator? || @account_user.agent?
  end

  def import?
    @account_user.administrator? || @account_user.agent?
  end

  def destroy?
    @account_user.administrator? || @account_user.agent?
  end
end
