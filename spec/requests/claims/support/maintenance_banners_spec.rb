require "rails_helper"

RSpec.describe "Maintenance banner settings", service: :claims, type: :request do
  let(:banner_params) do
    { enabled: true, title: "Planned maintenance", body: "The service will be unavailable tonight." }
  end

  context "when signed in as a support user" do
    before { sign_in_as create(:claims_support_user) }

    it "loads the singleton settings without creating duplicate banners" do
      2.times { get edit_claims_support_maintenance_banner_path }

      expect(response).to have_http_status(:ok)
      expect(Claims::MaintenanceBanner.count).to eq(1)
    end

    it "does not save or display an enabled banner with missing text" do
      patch claims_support_maintenance_banner_path, params: {
        claims_maintenance_banner: banner_params.merge(title: "", body: ""),
      }

      expect(response).to have_http_status(:unprocessable_entity)
      expect(response.body).to include("Enter a banner heading", "Enter banner body text")
      expect(Claims::MaintenanceBanner.sole).not_to be_enabled
    end
  end

  context "when not signed in" do
    it "requires authentication to view the settings" do
      get edit_claims_support_maintenance_banner_path

      expect(response).to redirect_to(sign_in_path)
      expect(Claims::MaintenanceBanner.count).to eq(0)
    end

    it "requires authentication to update the banner" do
      patch claims_support_maintenance_banner_path, params: { claims_maintenance_banner: banner_params }

      expect(response).to redirect_to(sign_in_path)
      expect(Claims::MaintenanceBanner.count).to eq(0)
    end
  end

  context "when signed in as a school user" do
    before { sign_in_as create(:claims_user, schools: [create(:claims_school)]) }

    it "does not allow access to settings" do
      get edit_claims_support_maintenance_banner_path

      expect(response).to redirect_to(sign_in_path)
      expect(Claims::MaintenanceBanner.count).to eq(0)
    end

    it "does not allow changes to the banner" do
      patch claims_support_maintenance_banner_path, params: { claims_maintenance_banner: banner_params }

      expect(response).to redirect_to(sign_in_path)
      expect(Claims::MaintenanceBanner.count).to eq(0)
    end
  end

  context "with a configured banner" do
    let!(:banner) { Claims::MaintenanceBanner.create!(**banner_params) }

    it "shows the banner on public claims pages" do
      get "/"

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("#maintenance-banner-title").text.strip).to eq("Important")
      expect(response.parsed_body.at_css(".govuk-notification-banner__content .govuk-notification-banner__heading").text).to include(banner.title)
      expect(response.parsed_body.at_css(".govuk-notification-banner__content").text).to include(banner.body)
    end

    it "hides the banner on public pages once disabled" do
      banner.update!(enabled: false)

      get "/"

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("#maintenance-banner-title")).to be_nil
    end

    it "does not show the claims banner on placements pages" do
      host! ENV.fetch("PLACEMENTS_HOST")

      get "/"

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.at_css("#maintenance-banner-title")).to be_nil
    end
  end
end
