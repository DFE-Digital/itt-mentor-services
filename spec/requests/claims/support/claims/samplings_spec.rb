require "rails_helper"

RSpec.describe "Samplings", type: :request do
  describe "GET /support/claims/sampling/claims", service: :claims do
    it "falls back to the last page when the requested page is out of range" do
      251.times do
        create(:claim, :submitted, status: :sampling_in_progress)
      end
      sign_in_as create(:claims_support_user)

      get claims_support_claims_samplings_path, params: { page: 11 }

      expect(response).to have_http_status(:ok)
    end
  end
end
