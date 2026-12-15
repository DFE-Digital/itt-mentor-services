class Claims::Sampling::CreateAndDeliver < ApplicationService
  def initialize(current_user:, claims:, csv_data:)
    @current_user = current_user
    @claims = claims
    @csv_data = csv_data
  end

  attr_reader :current_user, :claims, :csv_data

  def call
    claims.includes(:provider, :mentor_trainings, school: :region).group_by(&:provider).each do |provider, provider_claims|
      ActiveRecord::Base.transaction do |transaction|
        provider_claims.each do |claim|
          Claims::Claim::Sampling::InProgress.call(claim:, sampling_reason: sampling_reason(claim))
        end

        provider_sampling = Claims::ProviderSampling.create!(provider:, claims: provider_claims, sampling:, audit_response_days: audit_response_days(provider_claims))

        transaction.after_commit do
          provider_sampling.provider_users.each do |provider_user|
            Claims::ProviderMailer.sampling_checks_required(provider_sampling, provider_user).deliver_later
          end
        end
      end
    end

    Claims::ClaimActivity.create!(action: :sampling_uploaded, user: current_user, record: sampling)
  end

  private

  def sampling
    @sampling ||= Claims::Sampling.new
  end

  def audit_response_days(provider_claims)
    provider_claims.map { |claim| claim.claim_window.audit_response_days }.min
  end

  def sampling_reason(claim)
    csv_data.find { |csv_data| csv_data[:id] == claim.id }[:sampling_reason]
  end
end
