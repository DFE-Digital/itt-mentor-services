class AddAuditResponseDaysToClaimWindows < ActiveRecord::Migration[8.1]
  def change
    add_column :claim_windows, :audit_response_days, :integer, default: 30, null: false
  end
end
