class Claims::Support::MaintenanceBannersController < Claims::Support::ApplicationController
  before_action :set_maintenance_banner

  def edit; end

  def update
    if @maintenance_banner.update(maintenance_banner_params)
      redirect_to edit_claims_support_maintenance_banner_path, flash: { heading: t(".success") }
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def set_maintenance_banner
    authorize Claims::MaintenanceBanner
    @maintenance_banner = policy_scope(Claims::MaintenanceBanner).find_or_create_by!(singleton: true)
  end

  def maintenance_banner_params
    params.require(:claims_maintenance_banner).permit(:enabled, :title, :body)
  end
end
