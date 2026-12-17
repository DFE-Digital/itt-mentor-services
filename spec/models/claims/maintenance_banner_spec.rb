require "rails_helper"

RSpec.describe Claims::MaintenanceBanner, type: :model do
  subject(:banner) { described_class.new }

  it "allows an unconfigured banner to remain off" do
    expect(banner).to be_valid
  end

  it "requires a heading and body when enabled" do
    banner.enabled = true

    expect(banner).not_to be_valid
    expect(banner.errors[:title]).to include("Enter a banner heading")
    expect(banner.errors[:body]).to include("Enter banner body text")
  end

  it "allows a configured banner to be enabled" do
    banner.assign_attributes(enabled: true, title: "Planned maintenance", body: "The service will be unavailable tonight.")

    expect(banner).to be_valid
  end

  it "prevents a second banner at the database level" do
    described_class.create!

    expect {
      described_class.transaction(requires_new: true) { described_class.create! }
    }.to raise_error(ActiveRecord::RecordNotUnique)
  end

  it "prevents bypassing the singleton constraint" do
    banner.singleton = false

    expect(banner).not_to be_valid
    expect {
      described_class.transaction(requires_new: true) { banner.save!(validate: false) }
    }.to raise_error(ActiveRecord::StatementInvalid, /maintenance_banners_singleton/)
  end
end
