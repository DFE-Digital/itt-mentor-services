class Claims::ClaimWindow::NotifyAuditResponseDaysChanged < ApplicationService
  # Claims that have not been audited yet but could be sampled for audit later.
  AUDITABLE_STATUSES = %w[
    submitted
    payment_in_progress
    payment_information_requested
    payment_information_sent
    paid
  ].freeze

  def initialize(claim_window:, previous_days:, new_days:)
    @claim_window = claim_window
    @previous_days = previous_days
    @new_days = new_days
  end

  def call
    return if new_days == previous_days

    NotifyRateLimiter.call(
      collection: users,
      mailer: "Claims::UserMailer",
      mailer_method: :audit_response_period_changed_notification,
      mailer_args: [claim_window, previous_days, new_days],
    )
  end

  private

  attr_reader :claim_window, :previous_days, :new_days

  def users
    claims_users.where(id: school_user_ids).or(claims_users.where(id: provider_user_ids))
  end

  def claims_users
    User.where(type: %w[Claims::User Claims::ProviderUser])
  end

  def claims
    Claims::Claim.where(claim_window:, status: AUDITABLE_STATUSES)
  end

  def school_user_ids
    memberships_for("School", claims.select(:school_id))
  end

  def provider_user_ids
    memberships_for("Provider", claims.select(:provider_id))
  end

  def memberships_for(organisation_type, organisation_ids)
    UserMembership.where(organisation_type:, organisation_id: organisation_ids).select(:user_id)
  end
end
