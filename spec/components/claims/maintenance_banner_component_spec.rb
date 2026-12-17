require "rails_helper"

RSpec.describe Claims::MaintenanceBannerComponent, type: :component do
  it "does not render when no banner has been configured" do
    render_inline(described_class.new)

    expect(page).to have_no_css(".govuk-notification-banner")
  end

  it "does not render a disabled banner" do
    Claims::MaintenanceBanner.create!(title: "Planned maintenance", body: "The service will be unavailable tonight.")

    render_inline(described_class.new)

    expect(page).to have_no_css(".govuk-notification-banner")
  end

  it "renders a fixed Important title with an escaped content heading and body paragraphs" do
    Claims::MaintenanceBanner.create!(
      enabled: true,
      title: "<b>Planned maintenance</b>",
      body: "<script>alert('test')</script>\n\nThe service will be back tomorrow.",
    )

    render_inline(described_class.new)

    expect(page).to have_css('.govuk-notification-banner[role="region"][aria-labelledby="maintenance-banner-title"]')
    expect(page).to have_css(".govuk-notification-banner__header #maintenance-banner-title", exact_text: "Important", normalize_ws: true)
    expect(page).to have_css(".govuk-notification-banner__content .govuk-notification-banner__heading", exact_text: "<b>Planned maintenance</b>")
    expect(page).to have_css(".govuk-notification-banner__content p.govuk-body", count: 2)
    expect(page).to have_text("<script>alert('test')</script>")
    expect(page).to have_no_css("script, b, .govuk-notification-banner--success")
  end
end
