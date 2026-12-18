class Claims::Support::MaintenanceBannerPolicy < Claims::ApplicationPolicy
  def update?
    user.support_user?
  end

  class Scope < ApplicationPolicy::Scope
    def resolve
      user.support_user? ? scope.all : scope.none
    end
  end
end
