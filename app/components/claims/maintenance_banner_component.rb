class Claims::MaintenanceBannerComponent < ApplicationComponent
  private

  def render?
    banner.present?
  end

  def banner
    @banner ||= Claims::MaintenanceBanner.find_by(enabled: true)
  end
end
