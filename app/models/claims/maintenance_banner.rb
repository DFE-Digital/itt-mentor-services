class Claims::MaintenanceBanner < ApplicationRecord
  validates :singleton, inclusion: { in: [true] }
  validates :title, :body, presence: true, if: :enabled?
end
