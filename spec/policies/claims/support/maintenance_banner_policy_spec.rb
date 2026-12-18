require "rails_helper"

RSpec.describe Claims::Support::MaintenanceBannerPolicy do
  subject(:policy) { described_class }

  let(:support_user) { build(:claims_support_user) }
  let(:school_user) { build(:claims_user) }

  permissions :edit?, :update? do
    it "allows support users to manage the banner" do
      expect(policy).to permit(support_user, Claims::MaintenanceBanner)
    end

    it "denies school users access to banner settings" do
      expect(policy).not_to permit(school_user, Claims::MaintenanceBanner)
    end
  end

  describe "Scope" do
    let!(:banner) { Claims::MaintenanceBanner.create! }

    it "includes the banner for support users" do
      expect(described_class::Scope.new(support_user, Claims::MaintenanceBanner).resolve).to contain_exactly(banner)
    end

    it "excludes the banner for school users" do
      expect(described_class::Scope.new(school_user, Claims::MaintenanceBanner).resolve).to be_empty
    end
  end
end
