class AddAuditResponseDaysToClaimsAndProviderSamplings < ActiveRecord::Migration[8.1]
  # Existing audits were all given 30 days, so the default also acts as the backfill.
  def change
    add_column :claims, :audit_response_days, :integer, default: 30, null: false
    add_column :provider_samplings, :audit_response_days, :integer, default: 30, null: false
  end
end
