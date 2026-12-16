require "rails_helper"

describe Claims::Sampling::CreateAndDeliver do
  subject(:create_and_deliver) { described_class.call(current_user:, claims:, csv_data:) }

  let(:current_user) { create(:claims_support_user) }
  let!(:claim) { create(:claim, :paid) }
  let!(:provider_user) { create(:claims_provider_user, providers: [claim.provider]) }
  let(:claims) { Claims::Claim.where(id: claim.id) }
  let(:csv_data) { [{ id: claims.first.id, sampling_reason: "ABCD" }] }

  describe "#call" do
    context "when there are submitted claims" do
      it "creates a new claim activity, changes the status of 'paid' claims to 'sampling_in_progress'
        and enqueues the delivery of an email to the providers" do
        expect { create_and_deliver }.to change(Claims::Sampling, :count).by(1)
        .and change(Claims::ClaimActivity, :count).by(1)
        .and change { Claims::Claim.pluck(:status).uniq }.from(%w[paid]).to(%w[sampling_in_progress])
        .and change { Claims::Claim.pluck(:sampling_reason).uniq }.from([nil]).to(%w[ABCD])
        .and enqueue_mail(Claims::ProviderMailer, :sampling_checks_required).with(an_instance_of(Claims::ProviderSampling), provider_user)
      end

      it "stores the claim window's audit response days on the provider sampling" do
        claim.claim_window.update!(audit_response_days: 18)

        create_and_deliver

        expect(Claims::ProviderSampling.last.audit_response_days).to eq(18)
      end

      it "does not attach a CSV file to the provider sampling" do
        create_and_deliver

        expect(Claims::ProviderSampling.last.csv_file).not_to be_attached
      end
    end

    context "when claims for the same provider have different response periods" do
      let(:other_claim_window) { create(:claim_window, :upcoming, audit_response_days: 60) }
      let(:other_claim) { create(:claim, :paid, provider: claim.provider, claim_window: other_claim_window) }
      let(:claims) { Claims::Claim.where(id: [claim.id, other_claim.id]) }
      let(:csv_data) { claims.map { |sampled_claim| { id: sampled_claim.id, sampling_reason: "ABCD" } } }

      it "creates a separate provider sampling for each response period" do
        claim.claim_window.update!(audit_response_days: 18)

        create_and_deliver

        samplings = Claims::ProviderSampling.where(provider: claim.provider).order(:audit_response_days)
        expect(samplings.pluck(:audit_response_days)).to eq([18, 60])
        expect(samplings.map { |provider_sampling| provider_sampling.claims.pluck(:id) }.flatten)
          .to contain_exactly(claim.id, other_claim.id)
      end
    end
  end
end
