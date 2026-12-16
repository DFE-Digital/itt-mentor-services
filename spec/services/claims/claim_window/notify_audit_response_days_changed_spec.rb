require "rails_helper"

describe Claims::ClaimWindow::NotifyAuditResponseDaysChanged do
  subject(:notify) { described_class.call(claim_window:, previous_days:, new_days:) }

  let(:claim_window) { create(:claim_window, :current, audit_response_days: 18) }
  let(:previous_days) { 30 }
  let(:new_days) { 18 }

  let(:paid_claim) { create(:claim, :paid, claim_window:) }
  let(:audited_claim) { create(:claim, :audit_requested, claim_window:) }
  let!(:school_user) { create(:claims_user, schools: [paid_claim.school]) }
  let!(:provider_user) { create(:claims_provider_user, providers: [paid_claim.provider]) }

  before do
    create(:claims_user, schools: [audited_claim.school])
    create(:claims_provider_user, providers: [audited_claim.provider])
  end

  it "emails only users of claims that have not been audited" do
    expect { notify }.to have_enqueued_job(NotifyRateLimiterJob).with(
      anything,
      contain_exactly(school_user, provider_user),
      "Claims::UserMailer",
      :audit_response_period_changed_notification,
      [claim_window, previous_days, new_days],
      {},
    )
  end

  context "when the number of days has not changed" do
    let(:previous_days) { 18 }
    let(:new_days) { 18 }

    it "sends nothing" do
      expect { notify }.not_to have_enqueued_job(NotifyRateLimiterJob)
    end
  end
end
